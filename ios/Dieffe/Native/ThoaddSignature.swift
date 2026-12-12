import SwiftUI

// ─────────────────────────────────────────────────────────────────────────────
// Firma thoadd. (Thomas Addamo, che ha progettato e sviluppato l'app), variante
// «riga» con i colori dell'app: mattone e punto = colore d'accento, «ta» = lo
// sfondo (bianco in chiaro, nero in scuro: il bianco sull'accento scuro non
// arriva a 4,5:1). Stessi tracciati del sito (src/components/shared/ThoaddFirma.tsx):
// non ritoccarli.
// ─────────────────────────────────────────────────────────────────────────────

struct ThoaddSignature: View {
    @Environment(\.openURL) private var openURL

    var body: some View {
        Button {
            openURL(URL(string: "https://thoadd.com")!)
        } label: {
            HStack(spacing: 6) {
                ThoaddMark()
                    .frame(width: 20, height: 20)
                Text("Fatto da")
                    .font(.df(.footnote))
                    .foregroundStyle(.secondary)
                ThoaddName()
                    .frame(width: 63.6, height: 14)
                    .padding(.top, 1)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("App realizzata da thoadd")
        .accessibilityAddTraits(.isLink)
    }
}

/// Simbolo «ta»: mattone col colore d'accento, lettere ritagliate nello sfondo.
private struct ThoaddMark: View {
    var body: some View {
        Canvas { ctx, size in
            let k = size.width / 64
            ctx.fill(Path(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: 6 * k), with: .color(.accentColor))
            let ta = SVGPath.parse(ThoaddPaths.ta)
                .applying(CGAffineTransform(scaleX: 0.0407, y: 0.0407).concatenating(CGAffineTransform(translationX: 6.1, y: 58.3)).concatenating(CGAffineTransform(scaleX: k, y: k)))
            ctx.fill(ta, with: .color(Color(uiColor: .systemBackground)))
        }
        .accessibilityHidden(true)
    }
}

/// Nome «thoadd» nel colore del testo, punto finale col colore d'accento.
private struct ThoaddName: View {
    var body: some View {
        Canvas { ctx, size in
            // viewBox 0 -730 3454 760
            let k = size.height / 760
            let base = CGAffineTransform(translationX: 0, y: 730).concatenating(CGAffineTransform(scaleX: k, y: k))
            ctx.fill(SVGPath.parse(ThoaddPaths.nome).applying(base), with: .color(.primary))
            ctx.fill(SVGPath.parse(ThoaddPaths.punto).applying(CGAffineTransform(translationX: 3224, y: 0).concatenating(base)), with: .color(.accentColor))
        }
        .accessibilityHidden(true)
    }
}

/// Lettore minimo dei tracciati SVG del marchio: solo comandi assoluti M L H V Q Z.
private enum SVGPath {
    static func parse(_ d: String) -> Path {
        var path = Path()
        var tokens: [String] = []
        var cur = ""
        for ch in d {
            if ch.isLetter {
                if !cur.isEmpty { tokens.append(cur); cur = "" }
                tokens.append(String(ch))
            } else if ch == " " || ch == "," {
                if !cur.isEmpty { tokens.append(cur); cur = "" }
            } else if ch == "-" && !cur.isEmpty {
                tokens.append(cur); cur = "-"
            } else {
                cur.append(ch)
            }
        }
        if !cur.isEmpty { tokens.append(cur) }

        var i = 0
        var cmd = "M"
        var p = CGPoint.zero
        func num() -> CGFloat { defer { i += 1 }; return CGFloat(Double(tokens[i]) ?? 0) }
        while i < tokens.count {
            if let c = tokens[i].first, c.isLetter { cmd = tokens[i]; i += 1; if cmd == "Z" { path.closeSubpath(); continue } }
            switch cmd {
            case "M": p = CGPoint(x: num(), y: num()); path.move(to: p); cmd = "L"
            case "L": p = CGPoint(x: num(), y: num()); path.addLine(to: p)
            case "H": p.x = num(); path.addLine(to: p)
            case "V": p.y = num(); path.addLine(to: p)
            case "Q":
                let c = CGPoint(x: num(), y: num())
                p = CGPoint(x: num(), y: num())
                path.addQuadCurve(to: p, control: c)
            default: i += 1
            }
        }
        return path
    }
}

private enum ThoaddPaths {
    static let ta = "M268 13Q175 13 131.0 -36.5Q87 -86 87 -195V-402H12L15 -527H69Q101 -528 117.5 -537.0Q134 -546 138 -571L151 -645H242V-528H369V-397H242V-202Q242 -168 258.5 -152.0Q275 -136 309 -136Q328 -136 345.0 -140.0Q362 -144 373 -151V-2Q341 8 314.5 10.5Q288 13 268 13ZM522.0 14Q478.0 14 444.0 -3.5Q410.0 -21 391.0 -54.5Q372.0 -88 372.0 -136Q372.0 -181 389.5 -210.5Q407.0 -240 440.5 -257.5Q474.0 -275 521.0 -286.5Q568.0 -298 628.0 -307Q657.0 -312 676.5 -316.5Q696.0 -321 706.0 -331.0Q716.0 -341 716.0 -360Q716.0 -385 698.0 -403.0Q680.0 -421 640.0 -421Q612.0 -421 589.5 -411.0Q567.0 -401 551.0 -382.0Q535.0 -363 527.0 -336L385.0 -378Q398.0 -420 421.5 -451.0Q445.0 -482 478.0 -502.5Q511.0 -523 553.5 -532.5Q596.0 -542 644.0 -542Q724.0 -542 774.5 -516.5Q825.0 -491 849.5 -437.5Q874.0 -384 874.0 -300V-219Q874.0 -183 875.5 -146.5Q877.0 -110 879.5 -73.5Q882.0 -37 886.0 0H744.0Q740.0 -23 736.0 -55.5Q732.0 -88 730.0 -122H711.0Q697.0 -84 670.5 -52.5Q644.0 -21 606.5 -3.5Q569.0 14 522.0 14ZM595.0 -100Q613.0 -100 631.5 -106.5Q650.0 -113 667.0 -124.5Q684.0 -136 698.0 -153.0Q712.0 -170 719.0 -190L717.0 -269L739.0 -264Q720.0 -252 697.0 -245.0Q674.0 -238 650.5 -234.0Q627.0 -230 604.5 -225.5Q582.0 -221 564.5 -214.0Q547.0 -207 537.0 -195.0Q527.0 -183 527.0 -162Q527.0 -134 546.0 -117.0Q565.0 -100 595.0 -100Z"
    static let nome = "M268 13Q175 13 131.0 -36.5Q87 -86 87 -195V-402H12L15 -527H69Q101 -528 117.5 -537.0Q134 -546 138 -571L151 -645H242V-528H369V-397H242V-202Q242 -168 258.5 -152.0Q275 -136 309 -136Q328 -136 345.0 -140.0Q362 -144 373 -151V-2Q341 8 314.5 10.5Q288 13 268 13ZM413.0 0V-336V-720H574.0V-555Q574.0 -535 572.5 -513.5Q571.0 -492 567.5 -469.5Q564.0 -447 560.5 -424.0Q557.0 -401 552.0 -379H576.0Q590.0 -428 611.0 -464.5Q632.0 -501 666.0 -521.5Q700.0 -542 753.0 -542Q847.0 -542 893.5 -476.5Q940.0 -411 940.0 -275V0H778.0V-248Q778.0 -329 754.5 -369.5Q731.0 -410 683.0 -410Q646.0 -410 622.0 -387.0Q598.0 -364 586.0 -325.5Q574.0 -287 574.0 -240V0ZM1244.0 14Q1164.0 14 1102.5 -17.0Q1041.0 -48 1006.0 -110.0Q971.0 -172 971.0 -265Q971.0 -358 1006.0 -419.5Q1041.0 -481 1103.0 -511.5Q1165.0 -542 1245.0 -542Q1325.0 -542 1387.0 -511.0Q1449.0 -480 1484.0 -418.5Q1519.0 -357 1519.0 -264Q1519.0 -169 1483.0 -107.0Q1447.0 -45 1384.5 -15.5Q1322.0 14 1244.0 14ZM1249.0 -103Q1285.0 -103 1309.0 -119.5Q1333.0 -136 1345.0 -170.0Q1357.0 -204 1357.0 -254Q1357.0 -307 1344.0 -343.5Q1331.0 -380 1305.5 -399.5Q1280.0 -419 1240.0 -419Q1206.0 -419 1181.5 -402.5Q1157.0 -386 1145.0 -352.0Q1133.0 -318 1133.0 -267Q1133.0 -185 1163.5 -144.0Q1194.0 -103 1249.0 -103ZM1682.0 14Q1638.0 14 1604.0 -3.5Q1570.0 -21 1551.0 -54.5Q1532.0 -88 1532.0 -136Q1532.0 -181 1549.5 -210.5Q1567.0 -240 1600.5 -257.5Q1634.0 -275 1681.0 -286.5Q1728.0 -298 1788.0 -307Q1817.0 -312 1836.5 -316.5Q1856.0 -321 1866.0 -331.0Q1876.0 -341 1876.0 -360Q1876.0 -385 1858.0 -403.0Q1840.0 -421 1800.0 -421Q1772.0 -421 1749.5 -411.0Q1727.0 -401 1711.0 -382.0Q1695.0 -363 1687.0 -336L1545.0 -378Q1558.0 -420 1581.5 -451.0Q1605.0 -482 1638.0 -502.5Q1671.0 -523 1713.5 -532.5Q1756.0 -542 1804.0 -542Q1884.0 -542 1934.5 -516.5Q1985.0 -491 2009.5 -437.5Q2034.0 -384 2034.0 -300V-219Q2034.0 -183 2035.5 -146.5Q2037.0 -110 2039.5 -73.5Q2042.0 -37 2046.0 0H1904.0Q1900.0 -23 1896.0 -55.5Q1892.0 -88 1890.0 -122H1871.0Q1857.0 -84 1830.5 -52.5Q1804.0 -21 1766.5 -3.5Q1729.0 14 1682.0 14ZM1755.0 -100Q1773.0 -100 1791.5 -106.5Q1810.0 -113 1827.0 -124.5Q1844.0 -136 1858.0 -153.0Q1872.0 -170 1879.0 -190L1877.0 -269L1899.0 -264Q1880.0 -252 1857.0 -245.0Q1834.0 -238 1810.5 -234.0Q1787.0 -230 1764.5 -225.5Q1742.0 -221 1724.5 -214.0Q1707.0 -207 1697.0 -195.0Q1687.0 -183 1687.0 -162Q1687.0 -134 1706.0 -117.0Q1725.0 -100 1755.0 -100ZM2291.0 14Q2225.0 14 2175.5 -19.5Q2126.0 -53 2098.0 -115.5Q2070.0 -178 2070.0 -265Q2070.0 -345 2094.0 -407.0Q2118.0 -469 2165.5 -504.5Q2213.0 -540 2283.0 -540Q2333.0 -540 2367.5 -522.0Q2402.0 -504 2425.0 -468.0Q2448.0 -432 2462.0 -377H2487.0Q2480.0 -411 2474.0 -441.5Q2468.0 -472 2464.5 -498.5Q2461.0 -525 2461.0 -545V-720H2623.0V-258V0H2491.0L2489.0 -156H2467.0Q2456.0 -96 2432.5 -58.5Q2409.0 -21 2373.5 -3.5Q2338.0 14 2291.0 14ZM2349.0 -116Q2380.0 -116 2401.5 -129.5Q2423.0 -143 2436.0 -164.0Q2449.0 -185 2455.0 -209.0Q2461.0 -233 2461.0 -254V-275Q2461.0 -294 2456.0 -313.0Q2451.0 -332 2441.5 -350.0Q2432.0 -368 2418.0 -382.0Q2404.0 -396 2385.5 -404.0Q2367.0 -412 2345.0 -412Q2312.0 -412 2288.5 -394.0Q2265.0 -376 2252.5 -343.0Q2240.0 -310 2240.0 -265Q2240.0 -220 2253.0 -186.5Q2266.0 -153 2291.0 -134.5Q2316.0 -116 2349.0 -116ZM2885.0 14Q2819.0 14 2769.5 -19.5Q2720.0 -53 2692.0 -115.5Q2664.0 -178 2664.0 -265Q2664.0 -345 2688.0 -407.0Q2712.0 -469 2759.5 -504.5Q2807.0 -540 2877.0 -540Q2927.0 -540 2961.5 -522.0Q2996.0 -504 3019.0 -468.0Q3042.0 -432 3056.0 -377H3081.0Q3074.0 -411 3068.0 -441.5Q3062.0 -472 3058.5 -498.5Q3055.0 -525 3055.0 -545V-720H3217.0V-258V0H3085.0L3083.0 -156H3061.0Q3050.0 -96 3026.5 -58.5Q3003.0 -21 2967.5 -3.5Q2932.0 14 2885.0 14ZM2943.0 -116Q2974.0 -116 2995.5 -129.5Q3017.0 -143 3030.0 -164.0Q3043.0 -185 3049.0 -209.0Q3055.0 -233 3055.0 -254V-275Q3055.0 -294 3050.0 -313.0Q3045.0 -332 3035.5 -350.0Q3026.0 -368 3012.0 -382.0Q2998.0 -396 2979.5 -404.0Q2961.0 -412 2939.0 -412Q2906.0 -412 2882.5 -394.0Q2859.0 -376 2846.5 -343.0Q2834.0 -310 2834.0 -265Q2834.0 -220 2847.0 -186.5Q2860.0 -153 2885.0 -134.5Q2910.0 -116 2943.0 -116Z"
    static let punto = "M125 13Q73 13 47.5 -9.0Q22 -31 22 -77Q22 -124 47.5 -146.0Q73 -168 125 -168Q178 -168 204.0 -146.0Q230 -124 230 -77Q230 13 125 13Z"
}

#Preview {
    List { Section { } footer: { ThoaddSignature() } }
}
