import Foundation

// Le modifiche di un cantiere: si confronta com'era con com'è e si mandano solo le
// differenze. Date delle fasi, SAL raggiunti e numeri li ricalcola il server, poi si rilegge.

extension DataStore {
    func deleteSite(_ id: String) {
        guard allowsWriting() else { return }
        sites.removeAll { $0.id == id }
        send { try await Server.shared.send("DELETE", "/api/sites/\(id)") }
    }

    /// Sta sul preventivo principale: la stessa del pannello Sopralluogo.
    func logistics(of site: SiteRecord) -> Int? {
        if let editor = isLive ? openedEditor(for: site.quoteID) : editor(for: site.quoteID) { return editor.head.logistics }
        return site.remote?.logistics
    }

    func setLogistics(_ level: Int?, of site: SiteRecord) {
        if let editor = isLive ? openedEditor(for: site.quoteID) : editor(for: site.quoteID) { editor.setLogistics(level) } else {
            guard allowsWriting() else { return }
            send { try await Server.shared.send("PATCH", "/api/quotes/\(site.quoteID)/survey-board", ["logistics": level]) }
        }
        if let index = sites.firstIndex(where: { $0.id == site.id }) { sites[index].remote?.logistics = level }
    }

    /// Chiede consigli nuovi all'IA. Con `force` falso li rifà solo se il cantiere è cambiato.
    func renewAdvice(of site: String) async throws {
        guard isLive else { return try await Task.sleep(for: .seconds(1.4)) }
        guard allowsWriting() else { return }
        try await Server.shared.send("POST", "/api/sites/\(site)/insights", ["force": true])
        await loadSite(site)
    }

    func syncSite(from old: SiteRecord, to new: SiteRecord) {
        let path = "/api/sites/\(new.id)", server = Server.shared
        var work: [@MainActor () async throws -> Void] = []

        // Cantiere
        var site: JSON = [:]
        if new.name != old.name { site["name"] = new.name }
        if new.start != old.start || new.plannedEnd != old.plannedEnd {
            site.updateValue(new.start.map(ServerDate.text), forKey: "startDate")
            site.updateValue(new.plannedEnd.map(ServerDate.text), forKey: "plannedEndDate")
            if new.start == old.start { site["startDate"] = nil }
        }
        if new.dailyCost != old.dailyCost { site.updateValue(new.dailyCost, forKey: "dailyCost") }
        if new.penaltyPerDay != old.penaltyPerDay { site.updateValue(new.penaltyPerDay, forKey: "penaltyPerDay") }
        if new.marginPercent != old.marginPercent { site["marginPct"] = new.marginPercent }
        if !site.isEmpty { work.append { try await server.send("PATCH", path, site) } }

        // Fasi
        let phases = Dictionary(uniqueKeysWithValues: old.phases.map { ($0.id, $0) })
        for phase in new.phases {
            guard let before = phases[phase.id] else {
                work.append { [self] in
                    var json: JSON = ["title": phase.title, "weight": max(0, phase.weight)]
                    if let days = phase.days { json["durationDays"] = days }
                    if let note = phase.note { json["note"] = note }
                    serverIDs[phase.id] = try await server.send("POST", "\(path)/phases", json, as: Wire.ID.self).id
                }
                continue
            }
            var json: JSON = [:]
            if phase.title != before.title { json["title"] = phase.title }
            if phase.weight != before.weight { json["weight"] = max(0, phase.weight) }
            if phase.days != before.days, let days = phase.days { json["durationDays"] = days }
            if phase.note != before.note { json.updateValue(phase.note, forKey: "note") }
            if (phase.doneOn == nil) != (before.doneOn == nil) { json["done"] = phase.doneOn != nil }
            if !json.isEmpty { work.append { [self, json] in try await server.send("PATCH", "\(path)/phases/\(serverID(phase.id))", json) } }
        }
        delete(old.phases.map(\.id), new.phases.map(\.id), "phases", path, &work)
        let left = old.phases.map(\.id).filter { id in new.phases.contains { $0.id == id } }
        let wanted = new.phases.map(\.id).filter { phases[$0] != nil }
        if left != wanted {
            // Ogni spostamento porta una fase al suo posto, dalla prima all'ultima.
            var now = left
            for (index, id) in wanted.enumerated() where now[index] != id {
                now.removeAll { $0 == id }
                now.insert(id, at: index)
                work.append { [self] in try await server.send("PATCH", "\(path)/phases/\(serverID(id))", ["toIndex": index]) }
            }
        }

        // SAL
        let milestones = Dictionary(uniqueKeysWithValues: old.milestones.map { ($0.id, $0) })
        for item in new.milestones {
            guard let before = milestones[item.id] else {
                work.append { [self] in
                    let trigger = item.trigger.server
                    var json: JSON = ["label": item.label, "trigger": trigger.name]
                    if let percent = item.percent { json["percent"] = percent }
                    if let amount = item.amount { json["amount"] = amount }
                    if let phase = trigger.phase { json["phaseId"] = serverID(phase) }
                    if let quote = item.quoteID { json["quoteId"] = quote }
                    serverIDs[item.id] = try await server.send("POST", "\(path)/milestones", json, as: Wire.ID.self).id
                }
                continue
            }
            var json: JSON = [:]
            if item.label != before.label { json["label"] = item.label }
            if item.percent != before.percent { json.updateValue(item.percent, forKey: "percent") }
            if item.amount != before.amount { json.updateValue(item.amount, forKey: "amount") }
            if (item.reachedOn == nil) != (before.reachedOn == nil) { json["reached"] = item.reachedOn != nil }
            if (item.invoicedOn == nil) != (before.invoicedOn == nil) { json["invoiced"] = item.invoicedOn != nil }
            if (item.paidOn == nil) != (before.paidOn == nil) { json["paid"] = item.paidOn != nil }
            if item.invoiceNumber != before.invoiceNumber { json.updateValue(item.invoiceNumber, forKey: "invoiceNumber") }
            if item.trigger != before.trigger {
                let trigger = item.trigger.server
                json["trigger"] = trigger.name
                json.updateValue(trigger.phase.map(serverID), forKey: "phaseId")
            }
            if !json.isEmpty { work.append { [self, json] in try await server.send("PATCH", "\(path)/milestones/\(serverID(item.id))", json) } }
        }
        delete(old.milestones.map(\.id), new.milestones.map(\.id), "milestones", path, &work)

        // Calendario
        let events = Dictionary(uniqueKeysWithValues: old.events.map { ($0.id, $0) })
        for event in new.events where events[event.id] != event {
            let json: JSON = ["date": ServerDate.text(event.day), "endDate": event.endDay.map(ServerDate.text), "type": event.kind.rawValue,
                              "title": event.title.trimmed ?? event.kind.label, "notes": event.notes]
            if events[event.id] == nil {
                work.append { [self] in serverIDs[event.id] = try await server.send("POST", "\(path)/events", json, as: Wire.ID.self).id }
            } else {
                work.append { [self] in try await server.send("PATCH", "\(path)/events/\(serverID(event.id))", json) }
            }
        }
        delete(old.events.map(\.id), new.events.map(\.id), "events", path, &work)

        // Note
        let notes = Dictionary(uniqueKeysWithValues: old.notes.map { ($0.id, $0) })
        for note in new.notes where notes[note.id]?.text != note.text {
            if notes[note.id] == nil {
                work.append { [self] in serverIDs[note.id] = try await server.send("POST", "\(path)/notes", ["body": note.text], as: Wire.ID.self).id }
            } else {
                work.append { [self] in try await server.send("PATCH", "\(path)/notes/\(serverID(note.id))", ["body": note.text]) }
            }
        }
        delete(old.notes.map(\.id), new.notes.map(\.id), "notes", path, &work)

        // Foto
        let photos = Dictionary(uniqueKeysWithValues: old.photos.map { ($0.id, $0) })
        for photo in new.photos where photos[photo.id] != photo {
            if photos[photo.id] == nil {
                guard let file = photo.file else { continue }
                work.append { [self] in
                    let data = try await PhotoFile.jpeg(file, maxBytes: 4_000_000)
                    var fields: [String: String] = [:]
                    if let caption = photo.caption { fields["caption"] = caption }
                    if let phase = photo.phaseID { fields["phaseId"] = serverID(phase) }
                    let reply = try await server.upload("\(path)/photos", data, name: "foto.jpg", type: "image/jpeg", fields: fields)
                    if let id = try? JSONDecoder().decode(Wire.ID.self, from: reply).id { serverIDs[photo.id] = id }
                }
            } else {
                work.append { [self] in
                    try await server.send("PATCH", "\(path)/photos/\(serverID(photo.id))", ["caption": photo.caption, "phaseId": photo.phaseID.map(serverID)])
                }
            }
        }
        delete(old.photos.map(\.id), new.photos.map(\.id), "photos", path, &work)

        // Documenti
        let documents = Dictionary(uniqueKeysWithValues: old.documents.map { ($0.id, $0) })
        for document in new.documents where documents[document.id]?.name != document.name {
            if documents[document.id] == nil {
                guard let file = document.file else { continue }
                work.append { try await DocumentUpload.send(file, name: document.name, to: path) }
            } else {
                work.append { [self] in try await server.send("PATCH", "\(path)/documents/\(serverID(document.id))", ["name": document.name]) }
            }
        }
        delete(old.documents.map(\.id), new.documents.map(\.id), "documents", path, &work)

        // Archivio
        let isMoved = (new.completedOn == nil) != (old.completedOn == nil)
        if isMoved { work.append { try await server.send("POST", "\(path)/\(new.completedOn == nil ? "reopen" : "complete")") } }

        guard !work.isEmpty else { return }
        send { [self] in
            for step in work { try await step() }
            if isMoved {
                try await reloadQuotes()
                for quote in new.remote?.quotes ?? [] { Task { await openedEditor(for: quote.id)?.refresh() } }
            }
            // A cose fatte: rileggere prima farebbe sparire le modifiche in coda.
            Task {
                if isMoved { await reloadSites() }
                await loadSite(new.id)
            }
        }
    }

    private func delete(_ old: [String], _ new: [String], _ kind: String, _ path: String, _ work: inout [@MainActor () async throws -> Void]) {
        let kept = Set(new)
        for id in old where !kept.contains(id) {
            work.append { [self] in
                do { try await Server.shared.send("DELETE", "\(path)/\(kind)/\(serverID(id))") } catch ServerError.message(_, status: 404) {}
            }
        }
    }
}
