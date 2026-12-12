"use client";

import { usePageCrumb } from "@/lib/stores/page-crumb";
import { useMenuParam } from "@/hooks/use-menu-param";
import { useState, useCallback, useRef, useEffect, useLayoutEffect } from "react";
import Link from "next/link";
import { useRouter } from "next/navigation";
import dynamic from "next/dynamic";
import { toast } from "sonner";
import {
  Trash2,
  Download,
  ChevronDown,
  ChevronUp,
  ArrowLeft,
  MoreVertical,
  Lock,
  Unlock,
  FilePlus2,
  Copy,
  Plus,
  Loader2,
  Mail,
  MoreHorizontal,
  HardHat,
  ClipboardList,
} from "lucide-react";
import { SharePopover } from "./SharePopover";
import { DuplicateQuoteDialog } from "./DuplicateQuoteDialog";
import { SendQuoteEmailDialog, type EmailSentResult } from "./SendQuoteEmailDialog";
import { AiChatAssistant } from "./AiChatAssistant";
import { SurveyBoardPanel } from "./SurveyBoardPanel";
import { Button } from "@/components/ui/button";
import { Badge } from "@/components/ui/badge";
import {
  Dialog,
  DialogContent,
  DialogFooter,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog";
import {
  DropdownMenu,
  DropdownMenuContent,
  DropdownMenuItem,
  DropdownMenuTrigger,
  DropdownMenuSeparator,
} from "@/components/ui/dropdown-menu";
import { TotalsPanel } from "./TotalsPanel";
import { PdfExportSheet, prefersPdfSheet } from "@/components/shared/PdfExportSheet";
import { toPlainText } from "@/lib/rich-text";
import { QuoteHeaderForm } from "./QuoteHeaderForm";
import type { QuoteWithRelations, SectionWithItems, ItemWithImages } from "@/types";
import type { QuoteSite } from "@/lib/sites/quote-site";
import { lockInfo } from "@/lib/quote-lock";
import { QuoteReadOnlyContext } from "./quote-readonly";
import type { PriceListItem } from "@/lib/db/schema";
import { QUOTE_STATUS_LABELS, QUOTE_STATUS_COLORS, generateId, formatCurrency, formatDate } from "@/lib/utils";
import { calcQuoteTotals } from "@/lib/calculations";
import { usePermissions } from "@/hooks/use-permissions";
import { useQuoteTabs } from "@/lib/stores/quote-tabs";
import { format } from "date-fns";
import { it } from "date-fns/locale";
import { askConfirm } from "@/lib/native-dialog";

// ─── Skeleton shown while SectionsDragList bundle loads ──────────────────────

function SectionsSkeleton() {
  return (
    <div className="space-y-3">
      {[1, 2].map((i) => (
        <div key={i} className="h-14 bg-muted/30 rounded-lg animate-pulse" />
      ))}
    </div>
  );
}

// ─── Dynamic import: disables SSR for all dnd-kit code ───────────────────────
// dnd-kit generates non-deterministic aria IDs that differ between SSR and
// client, causing hydration mismatches. Loading client-only fixes this.

const SectionsDragList = dynamic(
  () => import("./SectionsDragList").then((m) => m.SectionsDragList),
  { ssr: false, loading: () => <SectionsSkeleton /> }
);

// ─── Signature section (admin view) ──────────────────────────────────────────

function SignatureSection({
  signature,
  quoteId,
  quoteStatus,
  canEdit,
  onRevoked,
}: {
  signature: QuoteWithRelations["signature"];
  quoteId: string;
  quoteStatus: string;
  canEdit: boolean;
  onRevoked: () => void;
}) {
  const [open, setOpen] = useState(false);
  const [confirmOpen, setConfirmOpen] = useState(false);
  const [revoking, setRevoking] = useState(false);

  const showRevokeButton = canEdit && (quoteStatus === "accepted" || quoteStatus === "rejected");

  async function handleRevoke() {
    setRevoking(true);
    try {
      const res = await fetch(`/api/quotes/${quoteId}/signature`, { method: "DELETE" });
      if (!res.ok) throw new Error();
      setConfirmOpen(false);
      toast.success("Accettazione annullata. Il preventivo è tornato in stato Inviato.");
      onRevoked();
    } catch {
      toast.error("Errore durante l'annullamento dell'accettazione.");
    } finally {
      setRevoking(false);
    }
  }

  return (
    <>
      <div className="surface overflow-hidden p-0">
        <button
          className="w-full flex items-center justify-between px-4 py-3 text-sm font-medium bg-muted/30 hover:bg-muted/50 transition-colors"
          onClick={() => setOpen((v) => !v)}
        >
          <span>Firma del cliente</span>
          {open ? <ChevronUp className="w-4 h-4 text-muted-foreground" /> : <ChevronDown className="w-4 h-4 text-muted-foreground" />}
        </button>
        {open && (
          <div className="p-4">
            {!signature ? (
              <p className="text-sm text-muted-foreground">Nessuna firma presente.</p>
            ) : (
              <div className="space-y-2 text-sm">
                <div className="flex gap-2">
                  <span className="text-muted-foreground w-32 shrink-0">Nome firmatario:</span>
                  <span className="font-medium">{signature.signerName}</span>
                </div>
                <div className="flex gap-2">
                  <span className="text-muted-foreground w-32 shrink-0">Azione:</span>
                  <span className={`font-medium ${signature.action === "accepted" ? "text-green-600" : "text-red-600"}`}>
                    {signature.action === "accepted" ? "✅ Accettato" : "❌ Rifiutato"}
                  </span>
                </div>
                <div className="flex gap-2">
                  <span className="text-muted-foreground w-32 shrink-0">Data e ora:</span>
                  <span>
                    {signature.signedAt
                      ? format(new Date(signature.signedAt as unknown as string), "dd/MM/yyyy HH:mm", { locale: it })
                      : "—"}
                  </span>
                </div>
                {signature.signerEmail && (
                  <div className="flex gap-2">
                    <span className="text-muted-foreground w-32 shrink-0">Email:</span>
                    <span>{signature.signerEmail}</span>
                  </div>
                )}
                {signature.ipAddress && (
                  <div className="flex gap-2">
                    <span className="text-muted-foreground w-32 shrink-0">IP address:</span>
                    <span className="font-mono text-xs">{signature.ipAddress}</span>
                  </div>
                )}
                <div className="flex gap-2 items-center">
                  <span className="text-muted-foreground w-32 shrink-0">Consenso IP:</span>
                  {signature.ipConsent ? (
                    <span className="inline-flex items-center gap-1 text-xs font-medium text-green-700 bg-green-50 border border-green-200 rounded-sm px-2 py-0.5">
                      ✓ IP registrato con consenso esplicito
                    </span>
                  ) : (
                    <span className="inline-flex items-center gap-1 text-xs font-medium text-zinc-500 bg-zinc-100 border border-zinc-200 rounded-sm px-2 py-0.5">
                      IP registrato senza consenso
                    </span>
                  )}
                </div>
                {signature.action === "accepted" && signature.signatureDataUrl && (
                  <div className="mt-3">
                    <p className="text-xs text-muted-foreground mb-1">Firma:</p>
                    {/* eslint-disable-next-line @next/next/no-img-element */}
                    <img
                      src={signature.signatureDataUrl}
                      alt="Firma"
                      style={{ maxWidth: 300, border: "1px solid #e5e7eb", borderRadius: 4 }}
                    />
                  </div>
                )}
              </div>
            )}
            {showRevokeButton && (
              <div className="mt-4 pt-3 border-t">
                <Button
                  variant="outline"
                  size="sm"
                  className="w-full sm:w-auto border-red-300 text-red-600 hover:bg-red-50 hover:text-red-700 hover:border-red-400"
                  onClick={() => setConfirmOpen(true)}
                >
                  Annulla accettazione
                </Button>
              </div>
            )}
          </div>
        )}
      </div>

      {/* Confirmation modal */}
      <Dialog open={confirmOpen} onOpenChange={(o) => !o && !revoking && setConfirmOpen(false)}>
        <DialogContent className="sm:max-w-md">
            <DialogHeader>
              <DialogTitle>Sei sicuro di voler annullare l&apos;accettazione?</DialogTitle>
            </DialogHeader>
            <ul className="text-sm text-muted-foreground space-y-1 list-disc list-inside">
              <li>Riporterà il preventivo in stato &quot;Inviato&quot;</li>
              <li>Eliminerà i dati della firma</li>
              <li>Rigenererà un nuovo link pubblico (se era attivo)</li>
            </ul>
            <DialogFooter>
              <Button variant="outline" onClick={() => setConfirmOpen(false)} disabled={revoking}>
                Annulla
              </Button>
              <Button
                variant="destructive"
                onClick={handleRevoke}
                disabled={revoking}
              >
                {revoking ? "In corso..." : "Conferma"}
              </Button>
            </DialogFooter>
        </DialogContent>
      </Dialog>
    </>
  );
}

// ─────────────────────────────────────────────────────────────────────────────

interface QuoteEditorProps {
  initialQuote: QuoteWithRelations;
  clients: { id: string; name: string }[];
  /** Preventivo principale (se questo è un lavoro extra) e lavori extra collegati. */
  related?: {
    parent: { id: string; code: string; title: string } | null;
    extras: { id: string; code: string; title: string; status: string }[];
  };
  /** Cantiere collegato (tasto "Vai al cantiere"); undefined = Gestione Cantieri non disponibile. */
  site?: QuoteSite;
  /** Annotazioni + foto del sopralluogo (numero sul tasto del pannello). */
  surveyCount?: number;
  /** Chi sta usando l'editor (autore delle annotazioni). */
  currentUser?: { id: string; name: string };
}

const SECTION_CODES = "ABCDEFGHIJKLMNOPQRSTUVWXYZ".split("");

/** Primo antenato che scorre verticalmente (null = scorre la finestra). */
function findScrollParent(el: HTMLElement): HTMLElement | null {
  for (let p = el.parentElement; p && p !== document.body; p = p.parentElement) {
    const oy = getComputedStyle(p).overflowY;
    if (oy === "auto" || oy === "scroll") return p;
  }
  return null;
}

export function QuoteEditor({ initialQuote, clients, related, site: initialSite, surveyCount = 0, currentUser }: QuoteEditorProps) {
  const router = useRouter();
  const { isViewer: roleViewer, isAdmin, role, can: perms } = usePermissions();
  const [quote, setQuote] = useState<QuoteWithRelations>(initialQuote);
  usePageCrumb(quote.code, quote.status);
  // Blocco (B1): manuale o automatico (inviato, rifiutato, lavori conclusi).
  // Bloccato = sola lettura per tutti, admin compresi (che sbloccano con un clic).
  const lock = lockInfo(quote, role);
  const isViewer = roleViewer || lock.locked;
  const [saveState, setSaveState] = useState<"saved" | "saving" | "unsaved">("saved");
  const [mobileTotalsOpen, setMobileTotalsOpen] = useState(false);
  const [readonlyBannerDismissed, setReadonlyBannerDismissed] = useState(false);
  const [priceListItems, setPriceListItems] = useState<PriceListItem[]>([]);
  const saveTimerRef = useRef<ReturnType<typeof setTimeout> | null>(null);
  const lastLearnRef = useRef<number>(0);

  // Registra il preventivo come tab aperto (esperienza editor a schede) e nei
  // "recenti" della Dashboard. Si aggiorna se cambiano codice/titolo.
  const openTab = useQuoteTabs((s) => s.openTab);
  const recordRecent = useQuoteTabs((s) => s.recordRecent);
  useEffect(() => {
    openTab({ id: quote.id, code: quote.code, title: quote.title });
    recordRecent(quote.id);
  }, [quote.id, quote.code, quote.title, openTab, recordRecent]);

  // Tracks section IDs currently being deleted, so performSave won't
  // re-insert them if a stale debounce fires concurrently with the DELETE.
  const deletedSectionIdsRef = useRef<Set<string>>(new Set());

  // Tracks items/sections whose server-side creation POST is still in flight.
  // performSave skips these to avoid a double-insert race; deleteItem/deleteSection
  // abort the in-flight POST instead of calling DELETE (which would be a no-op).
  const pendingItemIdsRef = useRef<Set<string>>(new Set());
  const pendingSectionIdsRef = useRef<Set<string>>(new Set());
  const itemAbortControllersRef = useRef<Map<string, AbortController>>(new Map());
  const sectionAbortControllersRef = useRef<Map<string, AbortController>>(new Map());

  useEffect(() => {
    if (isViewer) return;
    fetch("/api/price-list?isActive=true")
      .then((r) => r.ok ? r.json() : [])
      .then(setPriceListItems)
      .catch(() => {});
  }, [isViewer]);

  const scheduleSave = useCallback(
    (updatedQuote: QuoteWithRelations) => {
      if (isViewer) return;
      setSaveState("unsaved");
      if (saveTimerRef.current) clearTimeout(saveTimerRef.current);
      saveTimerRef.current = setTimeout(() => {
        performSave(updatedQuote);
      }, 1200);
    },
    [isViewer]
  );

  async function performSave(q: QuoteWithRelations) {
    setSaveState("saving");
    try {
      await fetch(`/api/quotes/${q.id}`, {
        method: "PATCH",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          title: q.title,
          clientId: q.clientId,
          projectAddress: q.projectAddress,
          vatRate: q.vatRate,
          discountType: q.discountType,
          discountValue: q.discountValue,
          notes: q.notes,
          paymentTerms: q.paymentTerms,
          validUntil: q.validUntil,
        }),
      });

      for (const section of q.sections) {
        // Skip sections with a pending DELETE (re-insert guard).
        if (deletedSectionIdsRef.current.has(section.id)) continue;
        // Skip sections whose create POST is still in flight (they're persisted separately).
        if (pendingSectionIdsRef.current.has(section.id)) continue;

        await fetch(`/api/quotes/${q.id}/sections`, {
          method: "POST",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify({
            id: section.id,
            code: section.code,
            title: section.title,
            description: section.description,
            orderIndex: section.orderIndex,
            sectionNote: section.sectionNote,
            isOptional: section.isOptional,
            isOptionalIncluded: section.isOptionalIncluded,
            lumpSum: section.lumpSum,
            lumpSumPrice: section.lumpSumPrice,
          }),
        });

        for (const item of section.items) {
          // Skip items whose create POST is still in flight.
          if (pendingItemIdsRef.current.has(item.id)) continue;

          await fetch(`/api/quotes/${q.id}/items`, {
            method: "POST",
            headers: { "Content-Type": "application/json" },
            body: JSON.stringify({
              id: item.id,
              sectionId: section.id,
              description: item.description,
              unitOfMeasure: item.unitOfMeasure,
              quantity: item.quantity,
              unitPrice: item.unitPrice,
              discount: item.discount,
              notes: item.notes,
              orderIndex: item.orderIndex,
            }),
          });
        }
      }

      setSaveState("saved");

      // Listino: registra l'uso delle voci e apprende quelle nuove (max una volta ogni 60s)
      const now = Date.now();
      if (now - lastLearnRef.current > 60000) {
        lastLearnRef.current = now;
        const allItems = q.sections.flatMap((s) => s.items);
        const learnableItems = allItems
          .filter((i) => i.description.trim().length >= 3)
          .map((i) => ({
            description: toPlainText(i.description),
            unitOfMeasure: i.unitOfMeasure,
            unitPrice: i.unitPrice,
          }));
        if (learnableItems.length > 0) {
          fetch("/api/ai/learn-items", {
            method: "POST",
            headers: { "Content-Type": "application/json" },
            body: JSON.stringify({ items: learnableItems }),
          }).catch(() => {});
        }
      }
    } catch {
      setSaveState("unsaved");
      toast.error("Errore durante il salvataggio");
    }
  }

  function updateQuote(patch: Partial<QuoteWithRelations>) {
    setQuote((prev) => {
      const updated = { ...prev, ...patch };
      scheduleSave(updated);
      return updated;
    });
  }

  async function addSection(isOptional = false) {
    const usedCodes = new Set(quote.sections.map((s) => s.code));
    const code =
      SECTION_CODES.find((c) => !usedCodes.has(c)) ??
      String(quote.sections.length + 1);

    const newSection: SectionWithItems = {
      id: generateId(),
      quoteId: quote.id,
      code,
      title: isOptional ? "Nuova sezione opzionale" : "Nuova sezione",
      description: null,
      sectionNote: null,
      orderIndex: quote.sections.length,
      isOptional,
      isOptionalIncluded: false,
      lumpSum: false,
      lumpSumPrice: null,
      items: [],
    };

    const controller = new AbortController();
    pendingSectionIdsRef.current.add(newSection.id);
    sectionAbortControllersRef.current.set(newSection.id, controller);

    // Optimistic UI update — no scheduleSave, create is persisted immediately below.
    setQuote((prev) => ({ ...prev, sections: [...prev.sections, newSection] }));

    try {
      const res = await fetch(`/api/quotes/${quote.id}/sections`, {
        method: "POST",
        signal: controller.signal,
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          id: newSection.id,
          code: newSection.code,
          title: newSection.title,
          description: newSection.description,
          orderIndex: newSection.orderIndex,
          sectionNote: newSection.sectionNote,
          isOptional: newSection.isOptional,
          isOptionalIncluded: newSection.isOptionalIncluded,
        }),
      });
      if (!res.ok) throw new Error("server");
    } catch (err) {
      if (err instanceof DOMException && err.name === "AbortError") {
        // Deleted before create completed; clean up in case POST already landed.
        fetch(`/api/quotes/${quote.id}/sections/${newSection.id}`, { method: "DELETE" }).catch(() => {});
      } else {
        setQuote((prev) => ({
          ...prev,
          sections: prev.sections.filter((s) => s.id !== newSection.id),
        }));
        toast.error("Errore durante la creazione della sezione");
      }
    } finally {
      pendingSectionIdsRef.current.delete(newSection.id);
      sectionAbortControllersRef.current.delete(newSection.id);
    }
  }

  function updateSection(sectionId: string, patch: Partial<SectionWithItems>) {
    updateQuote({
      sections: quote.sections.map((s) =>
        s.id === sectionId ? { ...s, ...patch } : s
      ),
    });
  }

  async function deleteSection(sectionId: string) {
    // If the section's create POST is still in flight, abort it instead of DELETE-ing.
    if (pendingSectionIdsRef.current.has(sectionId)) {
      sectionAbortControllersRef.current.get(sectionId)?.abort();
      setQuote((prev) => ({
        ...prev,
        sections: prev.sections.filter((s) => s.id !== sectionId),
      }));
      return;
    }

    // Mark as pending delete BEFORE state update so performSave won't re-insert.
    deletedSectionIdsRef.current.add(sectionId);

    updateQuote({
      sections: quote.sections.filter((s) => s.id !== sectionId),
    });

    try {
      const res = await fetch(
        `/api/quotes/${quote.id}/sections/${sectionId}`,
        { method: "DELETE" }
      );
      if (!res.ok) toast.error("Errore eliminazione sezione");
    } catch {
      toast.error("Errore eliminazione sezione");
    } finally {
      deletedSectionIdsRef.current.delete(sectionId);
    }
  }

  function handleSectionsReordered(reordered: SectionWithItems[]) {
    setQuote((prev) => ({ ...prev, sections: reordered }));
    fetch(`/api/quotes/${quote.id}/sections/reorder`, {
      method: "PATCH",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(reordered.map((s) => ({ id: s.id, orderIndex: s.orderIndex }))),
    }).catch(() => toast.error("Errore salvataggio ordine sezioni"));
  }

  async function addItem(sectionId: string) {
    const section = quote.sections.find((s) => s.id === sectionId);
    if (!section) return;

    const newItem: ItemWithImages = {
      id: generateId(),
      sectionId,
      description: "",
      unitOfMeasure: "n°",
      quantity: 1,
      unitPrice: 0,
      discount: 0,
      total: 0,
      notes: null,
      orderIndex: section.items.length,
      images: [],
    };

    const controller = new AbortController();
    pendingItemIdsRef.current.add(newItem.id);
    itemAbortControllersRef.current.set(newItem.id, controller);

    // Optimistic UI update — no scheduleSave, create is persisted immediately below.
    setQuote((prev) => ({
      ...prev,
      sections: prev.sections.map((s) =>
        s.id === sectionId ? { ...s, items: [...s.items, newItem] } : s
      ),
    }));

    try {
      const res = await fetch(`/api/quotes/${quote.id}/items`, {
        method: "POST",
        signal: controller.signal,
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          id: newItem.id,
          sectionId,
          description: newItem.description,
          unitOfMeasure: newItem.unitOfMeasure,
          quantity: newItem.quantity,
          unitPrice: newItem.unitPrice,
          discount: newItem.discount,
          notes: newItem.notes,
          orderIndex: newItem.orderIndex,
        }),
      });
      if (!res.ok) throw new Error("server");
    } catch (err) {
      if (err instanceof DOMException && err.name === "AbortError") {
        // Deleted before create completed; clean up in case POST already landed.
        fetch(`/api/quotes/${quote.id}/items/${newItem.id}`, { method: "DELETE" }).catch(() => {});
      } else {
        setQuote((prev) => ({
          ...prev,
          sections: prev.sections.map((s) =>
            s.id === sectionId ? { ...s, items: s.items.filter((i) => i.id !== newItem.id) } : s
          ),
        }));
        toast.error("Errore durante la creazione della voce");
      }
    } finally {
      pendingItemIdsRef.current.delete(newItem.id);
      itemAbortControllersRef.current.delete(newItem.id);
    }
  }

  function updateItem(sectionId: string, itemId: string, patch: Partial<ItemWithImages>) {
    const section = quote.sections.find((s) => s.id === sectionId);
    if (!section) return;

    const updatedItems = section.items.map((item) => {
      if (item.id !== itemId) return item;
      const updated = { ...item, ...patch };
      const qty = updated.quantity ?? 0;
      const price = updated.unitPrice ?? 0;
      const disc = updated.discount ?? 0;
      updated.total = qty * price * (1 - disc / 100);
      return updated;
    });

    updateSection(sectionId, { items: updatedItems });
  }

  function deleteItem(sectionId: string, itemId: string) {
    // Remove from UI immediately.
    setQuote((prev) => ({
      ...prev,
      sections: prev.sections.map((s) =>
        s.id === sectionId ? { ...s, items: s.items.filter((i) => i.id !== itemId) } : s
      ),
    }));

    if (pendingItemIdsRef.current.has(itemId)) {
      // Create POST still in flight — abort it; addItem's catch fires a cleanup DELETE.
      itemAbortControllersRef.current.get(itemId)?.abort();
      return;
    }

    // Item is confirmed server-side — DELETE immediately.
    fetch(`/api/quotes/${quote.id}/items/${itemId}`, { method: "DELETE" })
      .catch(() => toast.error("Errore eliminazione voce"));
  }

  async function duplicateItem(sectionId: string, itemId: string) {
    const section = quote.sections.find((s) => s.id === sectionId);
    if (!section) return;
    const orig = section.items.find((i) => i.id === itemId);
    if (!orig) return;

    const dup: ItemWithImages = {
      ...orig,
      id: generateId(),
      orderIndex: orig.orderIndex + 0.5,
      images: [],
    };
    const items = [...section.items, dup].sort((a, b) => a.orderIndex - b.orderIndex);

    const controller = new AbortController();
    pendingItemIdsRef.current.add(dup.id);
    itemAbortControllersRef.current.set(dup.id, controller);

    setQuote((prev) => ({
      ...prev,
      sections: prev.sections.map((s) =>
        s.id === sectionId ? { ...s, items } : s
      ),
    }));

    try {
      const res = await fetch(`/api/quotes/${quote.id}/items`, {
        method: "POST",
        signal: controller.signal,
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          id: dup.id,
          sectionId,
          description: dup.description,
          unitOfMeasure: dup.unitOfMeasure,
          quantity: dup.quantity,
          unitPrice: dup.unitPrice,
          discount: dup.discount,
          notes: dup.notes,
          orderIndex: dup.orderIndex,
        }),
      });
      if (!res.ok) throw new Error("server");
    } catch (err) {
      if (err instanceof DOMException && err.name === "AbortError") {
        fetch(`/api/quotes/${quote.id}/items/${dup.id}`, { method: "DELETE" }).catch(() => {});
      } else {
        setQuote((prev) => ({
          ...prev,
          sections: prev.sections.map((s) =>
            s.id === sectionId ? { ...s, items: s.items.filter((i) => i.id !== dup.id) } : s
          ),
        }));
        toast.error("Errore durante la duplicazione della voce");
      }
    } finally {
      pendingItemIdsRef.current.delete(dup.id);
      itemAbortControllersRef.current.delete(dup.id);
    }
  }

  function toggleOptionalIncluded(sectionId: string, value: boolean) {
    if (isViewer) return;
    setQuote((prev) => {
      const updated = {
        ...prev,
        sections: prev.sections.map((s) =>
          s.id === sectionId ? { ...s, isOptionalIncluded: value } : s
        ),
      };
      if (saveTimerRef.current) clearTimeout(saveTimerRef.current);
      performSave(updated);
      return updated;
    });
  }

  async function changeStatus(status: string) {
    const res = await fetch(`/api/quotes/${quote.id}/status`, {
      method: "PATCH",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ status }),
    });
    if (res.ok) {
      setQuote((prev) => ({ ...prev, status: status as never }));
      toast.success("Stato aggiornato");
      void refreshSite();
    } else {
      toast.error("Errore durante l'aggiornamento dello stato");
    }
  }

  async function deleteQuote() {
    if (!(await askConfirm("Spostare questo preventivo nel cestino?", { confirmLabel: "Sposta nel cestino" })))
      return;
    const res = await fetch(`/api/quotes/${quote.id}`, { method: "DELETE" });
    if (res.ok) {
      toast.success("Preventivo spostato nel cestino");
      router.push("/preventivi");
    }
  }

  const [pdfSheetOpen, setPdfSheetOpen] = useState(false);
  const [creatingExtra, setCreatingExtra] = useState(false);
  const [duplicateOpen, setDuplicateOpen] = useState(false);
  const [emailOpen, setEmailOpen] = useState(false);
  // Pannello «Sopralluogo»: annotazioni, foto e logistica (anche sulla bozza).
  const [surveyOpen, setSurveyOpen] = useState(false);
  const [surveyN, setSurveyN] = useState(surveyCount);

  /** Dopo l'invio per email: stato "Inviato" e nuovo link, se creati. */
  function handleEmailSent(r: EmailSentResult) {
    setQuote((prev) => ({
      ...prev,
      status: r.status as never,
      ...(r.link ? { publicToken: r.link.token, publicTokenExpiresAt: r.link.expiresAt as never } : {}),
    }));
    router.refresh();
  }

  // Riepilogo laterale fisso durante lo scorrimento, subito sotto la barra
  // degli strumenti (anch'essa fissa): ne misuriamo posizione e altezza dal
  // vivo, perché cambiano tra sito, app Mac (barra del titolo) e Windows.
  // L'altezza massima va calcolata sul contenitore che scorre davvero: su
  // desktop è il <main> sotto l'intestazione dell'app (e gli eventuali banner),
  // non l'intera finestra; altrimenti la parte bassa del riepilogo resta
  // fuori schermo e non si raggiunge.
  const toolbarRef = useRef<HTMLDivElement>(null);
  const [summaryTop, setSummaryTop] = useState(0);
  const [summaryMaxH, setSummaryMaxH] = useState<number | null>(null);
  useEffect(() => {
    const el = toolbarRef.current;
    if (!el) return;
    const measure = () => {
      // Ricalcolato ogni volta: sopra/sotto i 1024px cambia chi scorre.
      const scroller = findScrollParent(el);
      const top = (parseFloat(getComputedStyle(el).top) || 0) + el.offsetHeight;
      const visibleH = scroller ? scroller.clientHeight : window.innerHeight;
      setSummaryTop(top);
      setSummaryMaxH(Math.max(160, visibleH - top));
    };
    measure();
    const ro = new ResizeObserver(measure);
    ro.observe(el);
    // Il <main> si accorcia/allunga quando compaiono o si chiudono i banner.
    const main = el.closest("main");
    if (main) ro.observe(main);
    window.addEventListener("resize", measure);
    return () => {
      ro.disconnect();
      window.removeEventListener("resize", measure);
    };
  }, []);

  // ─── Cantiere collegato (A3) ─────────────────────────────────────────────
  const sitesEnabled = initialSite !== undefined;
  const [site, setSite] = useState<QuoteSite>(initialSite ?? null);
  async function refreshSite() {
    if (!sitesEnabled) return;
    const res = await fetch(`/api/quotes/${quote.id}/site`).catch(() => null);
    if (res?.ok) setSite(((await res.json()) as { site: QuoteSite }).site);
  }
  function explainNoSite() {
    const msg =
      quote.status === "draft"
        ? "Il cantiere si crea da solo quando il preventivo viene inviato al cliente (stato «Inviato») e parte quando è «Accettato»."
        : "Il preventivo non è più inviato né accettato: il cantiere torna disponibile se rimetti lo stato su «Inviato» o «Accettato».";
    toast.info("Nessun cantiere per questo preventivo", { description: msg });
  }
  const siteHint = site
    ? site.archivedAt
      ? `Apri il cantiere (in archivio${site.archiveReason === "completed" ? ": lavori conclusi" : ""})`
      : site.status === "active"
        ? "Apri il cantiere: avanzamento, SAL, calendario e foto"
        : "Apri il cantiere (in attesa di accettazione)"
    : "Come si crea il cantiere";

  // ─── Barra compatta (A6) ────────────────────────────────────────────────
  // Le etichette dei tasti spariscono (restano icona e tooltip) quando la
  // barra non ci sta più, misurando lo spazio reale e non la larghezza della
  // finestra: con la barra laterale aperta, i pannelli o più tasti il
  // passaggio avviene da solo. `need` = larghezza necessaria con le etichette,
  // misurata solo quando sono visibili (isteresi: niente sfarfallio).
  const titleRef = useRef<HTMLDivElement>(null);
  const actionsKey = [quote.status, lock.reason, lock.canRelock, quote.kind, !!site, sitesEnabled, isViewer, isAdmin].join("|");
  // Compatta solo per l'insieme di tasti misurato: se i tasti cambiano si
  // torna alle etichette e si rimisura.
  const [compactFor, setCompactFor] = useState<string | null>(null);
  const compact = compactFor === actionsKey;
  const needRef = useRef(0);
  useLayoutEffect(() => {
    const bar = toolbarRef.current;
    const title = titleRef.current;
    if (!bar || !title) return;
    const MIN_TITLE = 140;
    const check = () => {
      if (!compact) {
        needRef.current = bar.scrollWidth - title.offsetWidth + MIN_TITLE;
        if (bar.clientWidth < needRef.current) setCompactFor(actionsKey);
      } else if (bar.clientWidth >= needRef.current) {
        setCompactFor(null);
      }
    };
    check();
    const ro = new ResizeObserver(check);
    ro.observe(bar);
    return () => ro.disconnect();
  }, [compact, actionsKey]);
  const label = compact ? "sr-only" : "";

  // Comandi dalla barra dei menu dell'app desktop (File).
  useMenuParam("pdf", (v) => void exportQuote(v === "scarica" ? "pdf-download" : "pdf"));
  useMenuParam("extra", () => perms.createQuote && quote.kind !== "extra" && void createExtra());
  useMenuParam("duplica", () => perms.createQuote && setDuplicateOpen(true));
  useMenuParam("email", () => perms.editQuote && setEmailOpen(true));

  /** Nuovo lavoro extra collegato a questo preventivo (stesse intestazioni). */
  async function createExtra() {
    setCreatingExtra(true);
    const res = await fetch(`/api/quotes/${quote.id}/extras`, { method: "POST" });
    if (res.ok) {
      const { id } = await res.json();
      toast.success("Lavoro extra creato: aggiungi le lavorazioni");
      router.push(`/preventivi/${id}`);
    } else {
      toast.error("Impossibile creare il lavoro extra");
      setCreatingExtra(false);
    }
  }

  async function exportQuote(format: string) {
    const url = `/api/export/${format}/${quote.id}`;
    if (format === "pdf") {
      // Touch (iPhone/iPad/Android): pannello con Condividi/Scarica, perché
      // la nuova finestra sulla web-app installata non ha comandi.
      if (prefersPdfSheet()) setPdfSheetOpen(true);
      else window.open(url, "_blank");
      return;
    }
    const a = document.createElement("a");
    a.href = format === "pdf-download" ? `/api/export/pdf/${quote.id}?download=1` : url;
    a.download = "";
    a.click();
  }

  const [locking, setLocking] = useState(false);

  /** Blocca (admin) o riblocca, oppure sblocca (B1). */
  async function setLocked(locked: boolean) {
    setLocking(true);
    const res = await fetch(`/api/quotes/${quote.id}/${locked ? "lock" : "unlock"}`, { method: "PATCH" });
    setLocking(false);
    if (!res.ok) {
      const data = await res.json().catch(() => ({}));
      toast.error((data as { error?: string }).error ?? "Errore durante l'operazione.");
      return;
    }
    const now = new Date().toISOString();
    setQuote((q) => {
      if (locked) {
        // Riblocca un blocco automatico tolto a mano, altrimenti blocco dell'admin.
        return q.lockOverrideAt ? { ...q, lockOverrideAt: null } : { ...q, isLocked: true };
      }
      return q.isLocked
        ? { ...q, isLocked: false }
        : { ...q, lockOverrideAt: now as never, unlockRequestedAt: null };
    });
    toast.success(locked ? "Preventivo bloccato." : "Preventivo sbloccato: ora puoi modificarlo.");
  }
  function toggleLock() {
    void setLocked(!lock.locked);
  }
  async function requestUnlock() {
    setLocking(true);
    const res = await fetch(`/api/quotes/${quote.id}/unlock-request`, { method: "POST" });
    setLocking(false);
    if (res.ok) {
      setQuote((q) => ({ ...q, unlockRequestedAt: new Date().toISOString() as never }));
      toast.success("Richiesta inviata: l'amministratore riceve una notifica.");
    } else toast.error("Impossibile inviare la richiesta.");
  }
  /** L'admin rifiuta la richiesta, o chi l'ha fatta la ritira. */
  async function answerUnlockRequest() {
    setLocking(true);
    const res = await fetch(`/api/quotes/${quote.id}/unlock-request`, { method: "DELETE" });
    setLocking(false);
    if (res.ok) {
      setQuote((q) => ({ ...q, unlockRequestedAt: null }));
      toast.success(isAdmin ? "Richiesta rifiutata." : "Richiesta ritirata.");
    } else toast.error("Errore durante l'operazione.");
  }

  const totals = calcQuoteTotals(
    quote.sections,
    quote.vatRate,
    quote.discountType,
    quote.discountValue
  );

  useEffect(() => {
    function onKeyDown(e: KeyboardEvent) {
      if ((e.metaKey || e.ctrlKey) && e.key === "s") {
        e.preventDefault();
        if (saveTimerRef.current) clearTimeout(saveTimerRef.current);
        performSave(quote);
      }
    }
    window.addEventListener("keydown", onKeyDown);
    return () => window.removeEventListener("keydown", onKeyDown);
  }, [quote]);

  return (
    <QuoteReadOnlyContext.Provider value={lock.locked}>
    <div className="flex flex-col min-h-full">
      {/* Read-only banner */}
      {roleViewer && !readonlyBannerDismissed && (
        <div className="bg-muted/60 border-b px-4 py-2 flex items-center gap-2 text-sm text-muted-foreground">
          <Lock className="w-3.5 h-3.5 shrink-0" />
          <span>Modalità sola lettura — non hai i permessi per modificare questo preventivo.</span>
          <button
            className="ml-auto text-xs underline hover:text-foreground"
            onClick={() => setReadonlyBannerDismissed(true)}
          >
            Chiudi
          </button>
        </div>
      )}

      {/* Lavori extra: da dove viene questo extra, o quali extra ha questo preventivo */}
      {quote.kind === "extra" ? (
        <div className="flex items-center gap-2 border-b border-amber-200 bg-amber-50 px-4 py-2 text-sm text-amber-900 dark:border-amber-900 dark:bg-amber-950/40 dark:text-amber-200 md:px-6">
          <FilePlus2 className="h-4 w-4 shrink-0" />
          <span className="min-w-0 flex-1 truncate">
            <strong>Lavoro extra</strong>
            {related?.parent ? (
              <>
                {" "}del preventivo{" "}
                <button
                  type="button"
                  onClick={() => router.push(`/preventivi/${related.parent!.id}`)}
                  className="font-medium underline-offset-2 hover:underline"
                >
                  {related.parent.code} — {related.parent.title}
                </button>
              </>
            ) : null}
            <span className="hidden text-amber-800/80 dark:text-amber-300/80 sm:inline">
              {" "}· importo separato dal preventivo principale
            </span>
          </span>
        </div>
      ) : (
        !!related?.extras.length && (
          <div className="flex items-center gap-2 overflow-x-auto border-b bg-muted/30 px-4 py-2 text-sm md:px-6">
            <FilePlus2 className="h-4 w-4 shrink-0 text-amber-600 dark:text-amber-400" />
            <span className="shrink-0 font-medium">Lavori extra</span>
            {related.extras.map((x) => (
              <button
                key={x.id}
                type="button"
                onClick={() => router.push(`/preventivi/${x.id}`)}
                className="shrink-0 rounded-full bg-amber-100 px-2.5 py-0.5 font-mono text-xs font-semibold text-amber-800 transition-colors hover:bg-amber-200 dark:bg-amber-950 dark:text-amber-300"
                title={x.title}
              >
                {x.code.split("-").pop()}
              </button>
            ))}
            {perms.createQuote && (
              <button
                type="button"
                onClick={createExtra}
                disabled={creatingExtra}
                className="flex shrink-0 items-center gap-1 text-xs font-medium text-amber-700 hover:underline disabled:opacity-50 dark:text-amber-400"
              >
                <Plus className="h-3.5 w-3.5" /> Nuovo
              </button>
            )}
          </div>
        )
      )}

      {/* Blocco (B1): perché è in sola lettura e cosa si può fare */}
      {lock.locked && !roleViewer && (
        <div className="flex flex-wrap items-center gap-x-3 gap-y-1.5 border-b border-amber-200 bg-amber-50 px-4 py-2 text-sm text-amber-900 dark:border-amber-900 dark:bg-amber-950/40 dark:text-amber-200 md:px-6">
          <Lock className="h-4 w-4 shrink-0" />
          <span className="min-w-0 flex-1">
            <strong>{lock.title}.</strong> {lock.message}
            {lock.requestedAt && (
              <span className="ml-1 font-medium">
                {isAdmin ? "C'è una richiesta di sblocco in attesa." : "Richiesta di sblocco inviata all'amministratore."}
              </span>
            )}
          </span>
          <span className="flex shrink-0 items-center gap-2">
            {lock.canUnlock && (
              <Button size="sm" variant="outline" className="h-7 gap-1.5 bg-background" onClick={() => setLocked(false)} disabled={locking}>
                <Unlock className="h-3.5 w-3.5" /> {lock.requestedAt && isAdmin ? "Approva e sblocca" : "Sblocca"}
              </Button>
            )}
            {isAdmin && lock.requestedAt && (
              <Button size="sm" variant="ghost" className="h-7" onClick={() => answerUnlockRequest()} disabled={locking}>
                Rifiuta richiesta
              </Button>
            )}
            {lock.canRequest && !lock.requestedAt && (
              <Button size="sm" variant="outline" className="h-7 gap-1.5 bg-background" onClick={requestUnlock} disabled={locking}>
                <Mail className="h-3.5 w-3.5" /> Richiedi sblocco
              </Button>
            )}
            {lock.canRequest && lock.requestedAt && (
              <Button size="sm" variant="ghost" className="h-7" onClick={() => answerUnlockRequest()} disabled={locking}>
                Ritira richiesta
              </Button>
            )}
          </span>
        </div>
      )}

      {/* Toolbar */}
      <div ref={toolbarRef} className="sticky top-0 lg:top-[2.375rem] z-10 bg-background/85 backdrop-blur-xl lg:bg-background lg:backdrop-blur-none border-b px-2 md:px-6 pb-2.5 pt-[calc(env(safe-area-inset-top)+0.625rem)] lg:py-2.5 flex items-center gap-1.5 md:gap-3">
        <Button
          variant="ghost"
          size="sm"
          aria-label="Torna ai preventivi"
          className="gap-1.5 text-muted-foreground px-2 shrink-0"
          onClick={() => router.push("/preventivi")}
        >
          <ArrowLeft className="w-5 h-5 md:w-4 md:h-4" />
          <span className="hidden sm:inline">Preventivi</span>
        </Button>

        <div className="hidden md:block w-px h-4 bg-border" />

        {/* Codice + titolo: su mobile è l'unico punto in cui si capisce
            quale preventivo si sta modificando. */}
        <div ref={titleRef} className="flex-1 min-w-0">
          <h1 className="flex items-center gap-1.5 font-semibold text-sm leading-tight">
            <span className="truncate">{quote.code}</span>
            {lock.locked && (
              <Lock className="h-3.5 w-3.5 shrink-0 text-amber-600 dark:text-amber-400" aria-label={lock.title ?? "Bloccato"} />
            )}
            {quote.kind === "extra" && (
              <span className="shrink-0 rounded-full bg-amber-100 px-1.5 text-[11px] font-semibold text-amber-800 dark:bg-amber-950 dark:text-amber-300">
                Extra
              </span>
            )}
          </h1>
          <p className="md:hidden truncate text-[12px] leading-tight text-muted-foreground">
            {quote.title}
          </p>
        </div>

        {!isViewer && (
          <>
            <span className={`hidden ${compact ? "" : "sm:block"} text-xs text-muted-foreground shrink-0`}>
              {saveState === "saving"
                ? "Salvataggio..."
                : saveState === "saved"
                ? "✓ Salvato"
                : "Non salvato"}
            </span>
            {/* Su mobile lo stato di salvataggio è un pallino: occupa nulla
                ma resta leggibile a colpo d'occhio. */}
            <span
              aria-label={
                saveState === "saving"
                  ? "Salvataggio in corso"
                  : saveState === "saved"
                  ? "Salvato"
                  : "Non salvato"
              }
              title={
                saveState === "saving"
                  ? "Salvataggio..."
                  : saveState === "saved"
                  ? "Salvato"
                  : "Non salvato"
              }
              className={`${compact ? "" : "sm:hidden"} h-2 w-2 shrink-0 rounded-full ${
                saveState === "saving"
                  ? "bg-amber-400 animate-pulse"
                  : saveState === "saved"
                  ? "bg-emerald-500"
                  : "bg-muted-foreground/40"
              }`}
            />
          </>
        )}

        {perms.changeQuoteStatus && (!lock.locked || lock.reason === "sent" || isAdmin) ? (
          <DropdownMenu>
            <DropdownMenuTrigger asChild>
              <Button variant="outline" size="sm" className="gap-1.5 h-8 px-2 md:px-3">
                <Badge
                  variant="secondary"
                  className={`text-xs ${QUOTE_STATUS_COLORS[quote.status]}`}
                >
                  {QUOTE_STATUS_LABELS[quote.status]}
                </Badge>
                <ChevronDown className="w-3 h-3 hidden sm:block" />
              </Button>
            </DropdownMenuTrigger>
            <DropdownMenuContent align="end">
              {Object.entries(QUOTE_STATUS_LABELS).map(([k, v]) => (
                <DropdownMenuItem key={k} onClick={() => changeStatus(k)}>
                  {v}
                </DropdownMenuItem>
              ))}
            </DropdownMenuContent>
          </DropdownMenu>
        ) : (
          <Badge
            variant="secondary"
            className={`text-xs ${QUOTE_STATUS_COLORS[quote.status]}`}
          >
            {QUOTE_STATUS_LABELS[quote.status]}
          </Badge>
        )}

        {/* Azioni (da tablet in su): principali sempre visibili, le altre
            nel menu "Altro". In barra stretta restano solo le icone. */}
        <div className="hidden md:flex items-center gap-2 shrink-0">
          {perms.editQuote && (
            <SharePopover
              compact={compact}
              quoteId={quote.id}
              quoteStatus={quote.status}
              publicToken={quote.publicToken ?? null}
              publicTokenExpiresAt={quote.publicTokenExpiresAt ?? null}
              onTokenChange={(token, expiresAt) =>
                setQuote((prev) => ({
                  ...prev,
                  publicToken: token,
                  publicTokenExpiresAt: expiresAt as never,
                }))
              }
              onSendEmail={() => setEmailOpen(true)}
            />
          )}

          <DropdownMenu>
            <DropdownMenuTrigger asChild>
              <Button variant="outline" size="sm" className="gap-2" title="Esporta" aria-label="Esporta">
                <Download className="w-4 h-4" /> <span className={label}>Esporta</span>
                {!compact && <ChevronDown className="w-3.5 h-3.5" />}
              </Button>
            </DropdownMenuTrigger>
            <DropdownMenuContent align="end">
              <DropdownMenuItem onClick={() => exportQuote("pdf")}>PDF — anteprima</DropdownMenuItem>
              <DropdownMenuItem onClick={() => exportQuote("pdf-download")}>PDF — scarica</DropdownMenuItem>
              {perms.exportQuoteAdvanced && (
                <>
                  <DropdownMenuItem onClick={() => exportQuote("excel")}>Excel (.xlsx)</DropdownMenuItem>
                  <DropdownMenuItem onClick={() => exportQuote("csv")}>CSV</DropdownMenuItem>
                  <DropdownMenuItem onClick={() => exportQuote("json")}>JSON (backup)</DropdownMenuItem>
                </>
              )}
            </DropdownMenuContent>
          </DropdownMenu>

          <Button
            variant="outline"
            size="sm"
            className="gap-1.5 h-8"
            onClick={() => setSurveyOpen(true)}
            title="Annotazioni, foto e logistica del sopralluogo"
            aria-label={`Sopralluogo${surveyN ? `, ${surveyN} tra note e foto` : ""}`}
            data-tip="sopralluogo"
          >
            <ClipboardList className="w-3.5 h-3.5" />
            <span className={label}>Sopralluogo</span>
            {surveyN > 0 && (
              <span className="min-w-[1.1rem] rounded-full bg-primary px-1 text-[11px] font-semibold leading-4 text-primary-foreground tabular-nums">{surveyN}</span>
            )}
          </Button>

          {sitesEnabled &&
            (site ? (
              <Button asChild variant="outline" size="sm" className="gap-1.5 h-8" title={siteHint}>
                <Link href={`/cantieri/${site.id}`} aria-label={siteHint}>
                  <HardHat className="w-3.5 h-3.5" />
                  <span className={label}>Cantiere</span>
                </Link>
              </Button>
            ) : (
              <Button
                variant="ghost"
                size="sm"
                className="gap-1.5 h-8 text-muted-foreground"
                onClick={explainNoSite}
                title={siteHint}
                aria-label={siteHint}
              >
                <HardHat className="w-3.5 h-3.5" />
                <span className={label}>Cantiere</span>
              </Button>
            ))}

          {(perms.createQuote || perms.deleteQuote || isAdmin) && (
            <DropdownMenu>
              <DropdownMenuTrigger asChild>
                <Button variant="outline" size="icon" className="h-8 w-8" title="Altre azioni" aria-label="Altre azioni">
                  <MoreHorizontal className="w-4 h-4" />
                </Button>
              </DropdownMenuTrigger>
              <DropdownMenuContent align="end" className="w-60">
                {perms.createQuote && quote.kind !== "extra" && (
                  <DropdownMenuItem onClick={createExtra} disabled={creatingExtra}>
                    {creatingExtra ? <Loader2 className="w-4 h-4 mr-2 animate-spin" /> : <FilePlus2 className="w-4 h-4 mr-2" />}
                    Nuovo lavoro extra
                  </DropdownMenuItem>
                )}
                {perms.createQuote && (
                  <DropdownMenuItem onClick={() => setDuplicateOpen(true)}>
                    <Copy className="w-4 h-4 mr-2" /> Duplica preventivo
                  </DropdownMenuItem>
                )}
                {(lock.locked ? lock.canUnlock : isAdmin || lock.canRelock) && (
                  <DropdownMenuItem onClick={toggleLock} disabled={locking}>
                    {lock.locked ? <Unlock className="w-4 h-4 mr-2" /> : <Lock className="w-4 h-4 mr-2" />}
                    {lock.locked ? "Sblocca modifiche" : lock.canRelock ? "Riblocca" : "Blocca modifiche"}
                  </DropdownMenuItem>
                )}
                {perms.deleteQuote && (
                  <>
                    <DropdownMenuSeparator />
                    <DropdownMenuItem className="text-destructive focus:text-destructive" onClick={deleteQuote}>
                      <Trash2 className="w-4 h-4 mr-2" /> Elimina preventivo
                    </DropdownMenuItem>
                  </>
                )}
              </DropdownMenuContent>
            </DropdownMenu>
          )}
        </div>

        {/* Condivisione: prima era raggiungibile solo da desktop */}
        {perms.editQuote && (
          <div className="md:hidden shrink-0">
            <SharePopover
              quoteId={quote.id}
              quoteStatus={quote.status}
              publicToken={quote.publicToken ?? null}
              publicTokenExpiresAt={quote.publicTokenExpiresAt ?? null}
              onTokenChange={(token, expiresAt) =>
                setQuote((prev) => ({
                  ...prev,
                  publicToken: token,
                  publicTokenExpiresAt: expiresAt as never,
                }))
              }
              onSendEmail={() => setEmailOpen(true)}
            />
          </div>
        )}

        <DropdownMenu>
          <DropdownMenuTrigger asChild>
            <Button variant="ghost" size="icon" className="h-9 w-9 shrink-0 md:hidden">
              <MoreVertical className="w-5 h-5" />
            </Button>
          </DropdownMenuTrigger>
          <DropdownMenuContent align="end" className="w-56">
            <DropdownMenuItem onClick={() => setSurveyOpen(true)}>
              <ClipboardList className="w-4 h-4 mr-2" /> Sopralluogo{surveyN > 0 ? ` (${surveyN})` : ""}
            </DropdownMenuItem>
            {sitesEnabled &&
              (site ? (
                <DropdownMenuItem asChild>
                  <Link href={`/cantieri/${site.id}`}>
                    <HardHat className="w-4 h-4 mr-2" /> Vai al cantiere
                  </Link>
                </DropdownMenuItem>
              ) : (
                <DropdownMenuItem onClick={explainNoSite}>
                  <HardHat className="w-4 h-4 mr-2 opacity-50" /> Cantiere non ancora creato
                </DropdownMenuItem>
              ))}
            <DropdownMenuItem onClick={() => exportQuote("pdf")}>
              <Download className="w-4 h-4 mr-2" /> PDF (salva o condividi)
            </DropdownMenuItem>
            {perms.createQuote && quote.kind !== "extra" && (
              <DropdownMenuItem onClick={createExtra} disabled={creatingExtra}>
                <FilePlus2 className="w-4 h-4 mr-2" /> Nuovo lavoro extra
              </DropdownMenuItem>
            )}
            {perms.editQuote && (
              <DropdownMenuItem onClick={() => setEmailOpen(true)}>
                <Mail className="w-4 h-4 mr-2" /> Invia per email
              </DropdownMenuItem>
            )}
            {perms.createQuote && (
              <DropdownMenuItem onClick={() => setDuplicateOpen(true)}>
                <Copy className="w-4 h-4 mr-2" /> Duplica preventivo
              </DropdownMenuItem>
            )}
            {perms.exportQuoteAdvanced && (
              <>
                <DropdownMenuItem onClick={() => exportQuote("excel")}>
                  <Download className="w-4 h-4 mr-2" /> Excel (.xlsx)
                </DropdownMenuItem>
                <DropdownMenuItem onClick={() => exportQuote("csv")}>
                  <Download className="w-4 h-4 mr-2" /> CSV
                </DropdownMenuItem>
              </>
            )}
            {(lock.locked ? lock.canUnlock || lock.canRequest : isAdmin || lock.canRelock) && (
              <>
                <DropdownMenuSeparator />
                {lock.canRequest ? (
                  <DropdownMenuItem onClick={requestUnlock} disabled={locking || !!lock.requestedAt}>
                    <Mail className="w-4 h-4 mr-2" />
                    {lock.requestedAt ? "Sblocco già richiesto" : "Richiedi sblocco"}
                  </DropdownMenuItem>
                ) : (
                  <DropdownMenuItem onClick={toggleLock} disabled={locking}>
                    {lock.locked ? <Unlock className="w-4 h-4 mr-2" /> : <Lock className="w-4 h-4 mr-2" />}
                    {lock.locked ? "Sblocca modifiche" : lock.canRelock ? "Riblocca" : "Blocca modifiche"}
                  </DropdownMenuItem>
                )}
              </>
            )}
            {perms.deleteQuote && (
              <>
                <DropdownMenuSeparator />
                <DropdownMenuItem
                  className="text-destructive focus:text-destructive"
                  onClick={deleteQuote}
                >
                  <Trash2 className="w-4 h-4 mr-2" /> Elimina preventivo
                </DropdownMenuItem>
              </>
            )}
          </DropdownMenuContent>
        </DropdownMenu>
      </div>

      {/* Main content */}
      <div className="flex flex-1 gap-0 min-h-0">
        {/* Editor column */}
        <div className="flex-1 overflow-y-auto pb-[calc(5.5rem+env(safe-area-inset-bottom))] md:pb-6">
          <div className="max-w-6xl mx-auto px-4 pt-4 md:px-6 md:pt-6 lg:px-8 space-y-4">
            <QuoteHeaderForm
              quote={quote}
              clients={clients}
              onChange={(patch) => updateQuote(patch)}
            />

            {/* Sections — loaded client-only to avoid dnd-kit hydration mismatch */}
            <SectionsDragList
              sections={quote.sections}
              quoteId={quote.id}
              priceListItems={priceListItems}
              onSectionsReordered={handleSectionsReordered}
              onUpdateSection={updateSection}
              onDeleteSection={deleteSection}
              onAddItem={addItem}
              onUpdateItem={updateItem}
              onDeleteItem={deleteItem}
              onDuplicateItem={duplicateItem}
              onToggleOptionalIncluded={toggleOptionalIncluded}
              onAddSection={addSection}
            />

            {/* Firma del cliente */}
            <SignatureSection
              signature={quote.signature ?? null}
              quoteId={quote.id}
              quoteStatus={quote.status}
              canEdit={isAdmin}
              onRevoked={() =>
                setQuote((q) => ({
                  ...q,
                  status: "sent",
                  publicToken: null,
                  publicTokenExpiresAt: null,
                  signature: null,
                }))
              }
            />
          </div>
        </div>

        {/* Desktop totals panel (pb-24: l'ultima riga resta sopra il pulsante fisso della chat IA) */}
        <div className="hidden md:block w-72 shrink-0 border-l">
          <div
            className="sticky overflow-y-auto overscroll-contain px-4 pt-4 pb-24"
            style={{
              top: summaryTop,
              maxHeight: summaryMaxH != null ? summaryMaxH : `calc(100dvh - ${summaryTop}px)`,
            }}
          >
            <TotalsPanel
              sections={quote.sections}
              vatRate={quote.vatRate}
              discountType={quote.discountType}
              discountValue={quote.discountValue}
              paymentTerms={quote.paymentTerms}
              totals={totals}
              onChangeVat={(rate) => updateQuote({ vatRate: rate })}
              onChangeDiscount={(type, value) =>
                updateQuote({ discountType: type, discountValue: value })
              }
              onChangePaymentTerms={(terms) => updateQuote({ paymentTerms: terms })}
              onToggleOptionalIncluded={toggleOptionalIncluded}
            />
          </div>
        </div>
      </div>

      {/* Mobile totals bottom bar */}
      <div className="md:hidden fixed bottom-0 left-0 right-0 z-30">
        {mobileTotalsOpen && (
          <div className="fixed inset-0 z-20 flex flex-col justify-end">
            <div
              className="modal-backdrop absolute inset-0 bg-black/40 backdrop-blur-sm"
              onClick={() => setMobileTotalsOpen(false)}
            />
            <div className="sheet-in md:modal-pop relative bg-background rounded-t-sheet max-h-[85dvh] overflow-y-auto overscroll-contain">
              <div className="sticky top-0 z-10 bg-background/95 backdrop-blur-xl px-5 pb-3 pt-2 border-b">
                <div aria-hidden className="mx-auto mb-2 h-1 w-9 rounded-full bg-muted-foreground/25" />
                <div className="flex items-center justify-between">
                  <h3 className="font-semibold">Riepilogo preventivo</h3>
                  <button
                    onClick={() => setMobileTotalsOpen(false)}
                    aria-label="Chiudi riepilogo"
                    className="flex h-9 w-9 items-center justify-center rounded-full text-muted-foreground transition-transform active:scale-90"
                  >
                    <ChevronDown className="w-5 h-5" />
                  </button>
                </div>
              </div>
              <div className="p-5 pb-[calc(2rem+env(safe-area-inset-bottom))]">
                <TotalsPanel
                  sections={quote.sections}
                  vatRate={quote.vatRate}
                  discountType={quote.discountType}
                  discountValue={quote.discountValue}
                  paymentTerms={quote.paymentTerms}
                  totals={totals}
                  onChangeVat={(rate) => updateQuote({ vatRate: rate })}
                  onChangeDiscount={(type, value) =>
                    updateQuote({ discountType: type, discountValue: value })
                  }
                  onChangePaymentTerms={(terms) => updateQuote({ paymentTerms: terms })}
                  onToggleOptionalIncluded={toggleOptionalIncluded}
                />
              </div>
            </div>
          </div>
        )}

        <button
          onClick={() => setMobileTotalsOpen(true)}
          className="w-full bg-background/90 backdrop-blur-xl border-t px-5 pt-3 pb-[calc(0.75rem+env(safe-area-inset-bottom))] flex items-center justify-between shadow-lg"
        >
          <div className="text-left">
            <p className="text-xs text-muted-foreground">Totale</p>
            <p className="text-lg font-bold tabular-nums">{formatCurrency(totals.total)}</p>
          </div>
          <ChevronUp className="w-5 h-5 text-muted-foreground" />
        </button>
      </div>

      {/* AI Chat Assistant */}
      {!isViewer && <AiChatAssistant />}

      {pdfSheetOpen && (
        <PdfExportSheet
          url={`/api/export/pdf/${quote.id}`}
          title={`${quote.code}${quote.title ? ` — ${quote.title}` : ""}`}
          onClose={() => setPdfSheetOpen(false)}
        />
      )}

      {duplicateOpen && (
        <DuplicateQuoteDialog
          source={{
            id: quote.id,
            code: quote.code,
            title: quote.title,
            clientName: clients.find((c) => c.id === quote.clientId)?.name ?? null,
          }}
          onClose={() => setDuplicateOpen(false)}
        />
      )}

      <SurveyBoardPanel
        open={surveyOpen}
        onOpenChange={setSurveyOpen}
        quoteId={quote.id}
        isExtra={quote.kind === "extra"}
        siteId={site?.id ?? null}
        canWrite={!roleViewer}
        userId={currentUser?.id ?? ""}
        userName={currentUser?.name ?? ""}
        isAdmin={isAdmin}
        onCountChange={setSurveyN}
      />

      {emailOpen && (
        <SendQuoteEmailDialog
          quoteId={quote.id}
          quoteCode={quote.code}
          onClose={() => setEmailOpen(false)}
          onSent={handleEmailSent}
        />
      )}
    </div>
    </QuoteReadOnlyContext.Provider>
  );
}
