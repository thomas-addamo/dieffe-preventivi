"use client";

import { useRef, useState, useEffect, useCallback, useLayoutEffect } from "react";
import { createPortal } from "react-dom";
import {
  GripVertical,
  Copy,
  Trash2,
  Image as ImageIcon,
  Sparkles,
  Loader2,
  BookmarkPlus,
  CheckCircle2,
  ChevronDown,
  Info,
  EyeOff,
} from "lucide-react";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Dialog, DialogContent, DialogFooter, DialogHeader, DialogTitle } from "@/components/ui/dialog";
import {
  Select,
  SelectContent,
  SelectItem,
  SelectTrigger,
  SelectValue,
} from "@/components/ui/select";
import { useSortable } from "@dnd-kit/sortable";
import { CSS } from "@dnd-kit/utilities";
import { ImageUploader } from "./ImageUploader";
import type { ItemWithImages } from "@/types";
import type { PriceListItem } from "@/lib/db/schema";
import { UNIT_OF_MEASURES, formatCurrency } from "@/lib/utils";
import { useAutoCorrect } from "@/hooks/use-auto-correct";
import { usePermissions } from "@/hooks/use-permissions";
import { useMediaQuery } from "@/hooks/use-media-query";
import { useEditorPref } from "@/lib/editor-prefs";
import { toPlainText } from "@/lib/rich-text";
import { CATALOG, canonicalCategory } from "@/lib/price-list/taxonomy";
import { RichDescriptionEditor } from "./RichDescriptionEditor";
import { toast } from "sonner";

interface AiSuggestion {
  unitOfMeasure: string;
  unitPrice: number;
  shortLabel: string;
  improvedDescription: string;
  suggestedQuantity: number | null;
  confidence: "high" | "medium" | "low";
  priceSource: "listino" | "storico" | "mercato";
  priceRange: { min: number; max: number } | null;
  reasoning: string;
  matchedFromPriceList: boolean;
}

const SOURCE_LABELS: Record<AiSuggestion["priceSource"], string> = {
  listino: "dal listino",
  storico: "dallo storico",
  mercato: "prezzo di mercato",
};

interface SaveToListinoModalProps {
  item: ItemWithImages;
  categories: string[];
  onClose: () => void;
  onSaved: () => void;
}

function SaveToListinoModal({ item, categories, onClose, onSaved }: SaveToListinoModalProps) {
  const [form, setForm] = useState({
    description: toPlainText(item.description),
    unitOfMeasure: item.unitOfMeasure,
    unitPrice: String(item.unitPrice),
    category: canonicalCategory(null, toPlainText(item.description)),
    subcategory: "",
    notes: "",
  });
  const [saving, setSaving] = useState(false);
  const [similar, setSimilar] = useState<PriceListItem[]>([]);

  useEffect(() => {
    fetch("/api/price-list/check-similar", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ description: toPlainText(item.description) }),
    })
      .then((r) => r.json())
      .then((d) => setSimilar(d.similar ?? []))
      .catch(() => {});
  }, [item.description]);

  async function handleSave() {
    setSaving(true);
    const res = await fetch("/api/price-list", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        description: form.description,
        unitOfMeasure: form.unitOfMeasure,
        unitPrice: form.unitPrice,
        category: form.category,
        subcategory: form.subcategory.trim() || null,
        notes: form.notes || null,
      }),
    });
    setSaving(false);
    if (res.ok) {
      toast.success("Voce salvata nel listino");
      onSaved();
    } else {
      toast.error("Errore durante il salvataggio");
    }
  }

  return (
    <Dialog open onOpenChange={(o) => !o && onClose()}>
      <DialogContent className="sm:max-w-md">
        <DialogHeader>
          <DialogTitle>Salva nel listino prezzi</DialogTitle>
        </DialogHeader>
        <div className="space-y-4">
          {similar.length > 0 && (
            <div className="bg-amber-50 border border-amber-200 rounded-lg p-3 text-xs text-amber-800 space-y-1">
              <p className="font-medium">Attenzione: voci simili già nel listino:</p>
              {similar.map((s) => (
                <div key={s.id} className="pl-2">
                  &quot;{s.description}&quot; — €{s.unitPrice}/{s.unitOfMeasure}
                </div>
              ))}
            </div>
          )}
          <div className="space-y-1.5">
            <Label>Descrizione</Label>
            <textarea
              value={form.description}
              onChange={(e) => setForm({ ...form, description: e.target.value })}
              rows={2}
              className="w-full rounded-lg border border-input bg-card px-3 py-2 text-base shadow-2xs resize-none focus:outline-none focus:ring-2 focus:ring-ring/30 focus:border-ring md:text-[15.5px]"
            />
          </div>
          <div className="grid grid-cols-2 gap-3">
            <div className="space-y-1.5">
              <Label>U.M.</Label>
              <Select
                value={form.unitOfMeasure}
                onValueChange={(v) => setForm({ ...form, unitOfMeasure: v })}
              >
                <SelectTrigger>
                  <SelectValue />
                </SelectTrigger>
                <SelectContent>
                  {UNIT_OF_MEASURES.map((um) => (
                    <SelectItem key={um} value={um} >{um}</SelectItem>
                  ))}
                </SelectContent>
              </Select>
            </div>
            <div className="space-y-1.5">
              <Label>Prezzo unitario</Label>
              <Input
                type="number"
                value={form.unitPrice}
                onChange={(e) => setForm({ ...form, unitPrice: e.target.value })}
                step="0.01"
              />
            </div>
          </div>
          <div className="space-y-1.5">
            <Label>Categoria</Label>
            <Select
              value={form.category}
              onValueChange={(v) => setForm({ ...form, category: v })}
            >
              <SelectTrigger>
                <SelectValue />
              </SelectTrigger>
              <SelectContent>
                {(categories.length ? categories : CATALOG.map((c) => c.name)).map((c) => (
                  <SelectItem key={c} value={c} >{c}</SelectItem>
                ))}
              </SelectContent>
            </Select>
          </div>
          <div className="space-y-1.5">
            <Label>Sottocategoria (opzionale)</Label>
            <Input
              value={form.subcategory}
              onChange={(e) => setForm({ ...form, subcategory: e.target.value })}
              placeholder="Es: Gres porcellanato"
            />
            <p className="text-xs text-muted-foreground">Il codice viene assegnato in automatico dal catalogo.</p>
          </div>
        </div>
        <DialogFooter>
          <Button variant="outline" onClick={onClose}>Annulla</Button>
          <Button onClick={handleSave} disabled={saving || !form.description}>
            {saving ? <Loader2 className="w-4 h-4 animate-spin" /> : <BookmarkPlus className="w-4 h-4" />}
            Salva nel listino
          </Button>
        </DialogFooter>
      </DialogContent>
    </Dialog>
  );
}

/**
 * Dropdown autocomplete del listino reso via portal su <body>, con
 * posizionamento fixed che si ribalta verso l'alto quando non c'è spazio sotto.
 * Così non viene MAI tagliato dall'overflow della sezione/card contenitrice.
 */
function ListinoAutocomplete({
  anchorRef,
  items,
  onPick,
  onDisable,
}: {
  anchorRef: React.RefObject<HTMLElement | null>;
  items: PriceListItem[];
  onPick: (p: PriceListItem) => void;
  onDisable: () => void;
}) {
  const [pos, setPos] = useState<{ left: number; top: number; width: number; flipUp: boolean } | null>(null);

  useLayoutEffect(() => {
    function update() {
      const el = anchorRef.current;
      // offsetParent === null ⇒ elemento nascosto (display:none del layout
      // desktop/mobile non attivo): non renderizzare il suo portale.
      if (!el || el.offsetParent === null) {
        setPos(null);
        return;
      }
      const r = el.getBoundingClientRect();
      const estHeight = Math.min(items.length * 36 + 30, 240);
      const spaceBelow = window.innerHeight - r.bottom;
      const flipUp = spaceBelow < estHeight && r.top > spaceBelow;
      setPos({
        left: r.left,
        top: flipUp ? r.top : r.bottom,
        width: Math.max(r.width, 220),
        flipUp,
      });
    }
    update();
    window.addEventListener("scroll", update, true);
    window.addEventListener("resize", update);
    return () => {
      window.removeEventListener("scroll", update, true);
      window.removeEventListener("resize", update);
    };
  }, [anchorRef, items.length]);

  if (!pos || typeof document === "undefined") return null;

  return createPortal(
    <div
      className="fixed z-[60] bg-background border rounded-xl shadow-lg divide-y overflow-hidden text-xs max-h-60 overflow-y-auto"
      style={{
        left: pos.left,
        width: pos.width,
        ...(pos.flipUp
          ? { bottom: window.innerHeight - pos.top + 4 }
          : { top: pos.top + 4 }),
      }}
    >
      <div className="px-3 py-1.5 text-muted-foreground font-medium bg-muted sticky top-0 flex items-center justify-between gap-2">
        <span>Dal listino:</span>
        <button
          type="button"
          onMouseDown={(e) => {
            e.preventDefault();
            onDisable();
          }}
          className="flex items-center gap-1 font-normal text-[12px] hover:text-foreground"
          title="Non mostrare più il listino mentre scrivi (riattivabile da Impostazioni)"
        >
          <EyeOff className="w-3 h-3" /> Non mostrare più
        </button>
      </div>
      {items.map((p) => (
        <button
          key={p.id}
          type="button"
          onMouseDown={(e) => {
            e.preventDefault();
            onPick(p);
          }}
          className="w-full text-left px-3 py-2 hover:bg-muted/40 flex items-center justify-between gap-2"
        >
          <span className="flex-1 truncate">
            {p.code && <span className="font-mono text-violet-500 mr-1">{p.code}</span>}
            {p.description}
          </span>
          <span className="shrink-0 text-muted-foreground">{p.unitOfMeasure} €{p.unitPrice}</span>
        </button>
      ))}
    </div>,
    document.body
  );
}

/**
 * Campo mobile con etichetta sopra: senza etichette i quattro input numerici
 * della riga (U.M. / Qtà / Prezzo / Sconto) erano indistinguibili da telefono.
 */
function MobileField({
  label,
  children,
}: {
  label: string;
  children: React.ReactNode;
}) {
  return (
    <div className="min-w-0 space-y-1">
      <span className="block truncate text-[11px] font-medium uppercase tracking-wider text-muted-foreground">
        {label}
      </span>
      {children}
    </div>
  );
}

/** Segna l'ora dell'ultima chiamata AI (anti-raffica tra miglioramento e suggerimento). */
function markAiCall(ref: React.RefObject<number>) {
  ref.current = Date.now();
}

interface LineItemProps {
  item: ItemWithImages;
  itemNumber: string;
  quoteId: string;
  priceListItems?: PriceListItem[];
  onUpdate: (patch: Partial<ItemWithImages>) => void;
  onDelete: () => void;
  onDuplicate: () => void;
}

export function LineItem({
  item,
  itemNumber,
  quoteId,
  priceListItems = [],
  onUpdate,
  onDelete,
  onDuplicate,
}: LineItemProps) {
  const [showImages, setShowImages] = useState(false);
  const { isViewer, can: perms } = usePermissions();
  const descAnchorRef = useRef<HTMLDivElement>(null);
  // Correzione automatica (B2): descrizione (editor ricco, si applica uscendo
  // dal campo) e note della voce.
  const itemNotesRef = useRef<HTMLInputElement>(null);
  useAutoCorrect({
    pref: "autoCorrectDescriptions",
    label: "Descrizione",
    value: item.description,
    onChange: (description) => onUpdate({ description }),
    richSelector: `[data-autocorrect="${item.id}"]`,
    disabled: isViewer,
  });
  useAutoCorrect({
    pref: "autoCorrectNotes",
    label: "Nota",
    value: item.notes,
    onChange: (notes) => onUpdate({ notes }),
    inputRef: itemNotesRef,
    disabled: isViewer,
  });
  // Un solo layout montato alla volta: ogni voce ha UN editor rich-text.
  const isDesktop = useMediaQuery("(min-width: 768px)", true);

  // Preferenze personali (Impostazioni → Assistenza alla scrittura)
  const [listinoEnabled, setListinoEnabled] = useEditorPref("listinoAutocomplete");
  const [aiEnabled, setAiEnabled] = useEditorPref("aiPriceSuggestions");

  // Autocomplete state
  const [showAutocomplete, setShowAutocomplete] = useState(false);
  const [autocompleteItems, setAutocompleteItems] = useState<PriceListItem[]>([]);

  // AI state
  const [aiLoading, setAiLoading] = useState(false);
  const [aiImproving, setAiImproving] = useState(false);
  const [aiSuggestion, setAiSuggestion] = useState<AiSuggestion | null>(null);
  const [suggestionIgnored, setSuggestionIgnored] = useState(false);
  const [suggestionExpanded, setSuggestionExpanded] = useState(false);
  const aiDebounceRef = useRef<ReturnType<typeof setTimeout> | null>(null);
  const lastAiCallRef = useRef<number>(0);

  // Save to listino
  const [showSaveModal, setShowSaveModal] = useState(false);
  const [listinoCategories, setListinoCategories] = useState<string[]>([]);

  const {
    attributes,
    listeners,
    setNodeRef,
    transform,
    transition,
    isDragging,
  } = useSortable({ id: item.id });

  const dragStyle = {
    transform: CSS.Transform.toString(transform),
    transition,
    opacity: isDragging ? 0.5 : 1,
  };

  /** Voci del listino che contengono almeno una parola del testo scritto. */
  function matchListino(plain: string) {
    if (!listinoEnabled || plain.length < 3 || priceListItems.length === 0) {
      setShowAutocomplete(false);
      return;
    }
    const words = plain.toLowerCase().split(/\s+/).filter((w) => w.length > 2);
    const matches = priceListItems
      .filter((p) => {
        const desc = p.description.toLowerCase();
        return words.some((w) => desc.includes(w));
      })
      .slice(0, 5);
    setAutocompleteItems(matches);
    setShowAutocomplete(matches.length > 0);
  }

  function handleDescriptionChange(value: string) {
    onUpdate({ description: value });
    setSuggestionIgnored(false);
    setAiSuggestion(null);
    setSuggestionExpanded(false);

    // Listino e AI lavorano sul testo in chiaro, senza marcatori di formato.
    const plain = toPlainText(value);
    matchListino(plain);
    if (!isViewer) {
      scheduleAiSuggest(plain);
    }
  }

  function disableListino() {
    setListinoEnabled(false);
    setShowAutocomplete(false);
    toast("Listino nascosto durante la scrittura", {
      description: "Puoi riattivarlo da Impostazioni → Assistenza alla scrittura.",
      action: { label: "Annulla", onClick: () => setListinoEnabled(true) },
    });
  }

  function disableAiSuggestions() {
    setAiEnabled(false);
    setAiSuggestion(null);
    setSuggestionExpanded(false);
    if (aiDebounceRef.current) clearTimeout(aiDebounceRef.current);
    toast("Suggerimenti di prezzo disattivati", {
      description: "Puoi riattivarli da Impostazioni → Assistenza alla scrittura.",
      action: { label: "Annulla", onClick: () => setAiEnabled(true) },
    });
  }

  function applyFromListino(p: PriceListItem) {
    onUpdate({
      description: p.description,
      unitOfMeasure: p.unitOfMeasure,
      unitPrice: parseFloat(p.unitPrice),
    });
    setShowAutocomplete(false);
    setAiSuggestion(null);
  }

  const scheduleAiSuggest = useCallback(
    (description: string) => {
      if (aiDebounceRef.current) clearTimeout(aiDebounceRef.current);
      if (description.length < 10 || !aiEnabled) return;
      if (item.unitPrice > 0 && item.unitOfMeasure !== "n°") return;

      aiDebounceRef.current = setTimeout(async () => {
        // Skip if another AI call was made less than 4 seconds ago
        if (Date.now() - lastAiCallRef.current < 4000) return;
        lastAiCallRef.current = Date.now();
        setAiLoading(true);
        try {
          const res = await fetch("/api/ai/suggest-price", {
            method: "POST",
            headers: { "Content-Type": "application/json" },
            body: JSON.stringify({ description }),
            signal: AbortSignal.timeout(20000),
          });
          if (!res.ok) return;
          const { suggestion } = await res.json();
          if (suggestion && (suggestion.confidence === "high" || suggestion.confidence === "medium")) {
            setAiSuggestion(suggestion);
          }
        } catch {
          // silent fallback
        } finally {
          setAiLoading(false);
        }
      }, 2000);
    },
    [item.unitPrice, item.unitOfMeasure, aiEnabled]
  );

  // Se l'utente spegne i suggerimenti mentre uno è in attesa, annullalo.
  useEffect(() => {
    if (!aiEnabled && aiDebounceRef.current) clearTimeout(aiDebounceRef.current);
  }, [aiEnabled]);

  const plainDescription = toPlainText(item.description);

  async function handleAiImprove() {
    if (plainDescription.length < 3) return;
    setAiImproving(true);
    markAiCall(lastAiCallRef);
    try {
      const res = await fetch("/api/ai/improve-description", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ description: plainDescription }),
        signal: AbortSignal.timeout(20000),
      });
      if (res.status === 429) {
        const data = await res.json().catch(() => ({}));
        toast.error(data.error ?? "Troppe richieste AI. Attendi qualche secondo e riprova.");
        return;
      }
      if (!res.ok) {
        toast.error("Errore AI. Riprova.");
        return;
      }
      const { improvedDescription } = await res.json();
      if (improvedDescription) {
        onUpdate({ description: improvedDescription });
        toast.success("Descrizione migliorata dall'AI ✨");
      }
    } catch {
      toast.error("Errore AI. Riprova.");
    } finally {
      setAiImproving(false);
    }
  }

  function applySuggestion(useFullDescription = false) {
    if (!aiSuggestion) return;
    const patch: Partial<ItemWithImages> = {
      description: useFullDescription
        ? aiSuggestion.improvedDescription || item.description
        : aiSuggestion.shortLabel || item.description,
      unitOfMeasure: aiSuggestion.unitOfMeasure,
      unitPrice: aiSuggestion.unitPrice,
    };
    // Applica anche la quantità suggerita (es. da "3x3" → 9), così non resta
    // solo il prezzo: l'utente voleva che inserisse "quello che dice".
    if (
      aiSuggestion.suggestedQuantity != null &&
      aiSuggestion.suggestedQuantity > 0 &&
      (item.quantity === 0 || item.quantity === 1)
    ) {
      patch.quantity = aiSuggestion.suggestedQuantity;
    }
    onUpdate(patch);
    setAiSuggestion(null);
    setSuggestionExpanded(false);
  }

  async function openSaveToListino() {
    const res = await fetch("/api/price-list/categories");
    if (res.ok) setListinoCategories(await res.json());
    setShowSaveModal(true);
  }

  const showAiBanner =
    !!aiSuggestion &&
    aiEnabled &&
    !suggestionIgnored &&
    !(showAutocomplete && listinoEnabled) &&
    !isViewer;

  const descriptionBlock = (isMobile: boolean) => (
    <div className="relative min-w-0 flex-1">
      <div className="flex items-start gap-1">
        <div className="min-w-0 flex-1" data-autocorrect={item.id}>
          <RichDescriptionEditor
            anchorRef={descAnchorRef}
            value={item.description}
            onChange={handleDescriptionChange}
            readOnly={isViewer}
            minHeightClass={isMobile ? "min-h-[44px]" : "min-h-7"}
            onFocus={() => matchListino(plainDescription)}
            onBlur={() => setTimeout(() => setShowAutocomplete(false), 200)}
            onEscape={() => setShowAutocomplete(false)}
          />
        </div>
        {!isViewer && (
          <button
            type="button"
            onClick={handleAiImprove}
            disabled={aiImproving || plainDescription.length < 3}
            title={plainDescription.length < 3 ? "Scrivi prima una descrizione" : "Migliora con AI"}
            className="shrink-0 mt-1 p-0.5 rounded-sm text-violet-400 hover:text-violet-600 disabled:opacity-30 disabled:cursor-not-allowed transition-colors"
          >
            {aiImproving ? (
              <Loader2 className="w-3.5 h-3.5 animate-spin" />
            ) : (
              <Sparkles className="w-3.5 h-3.5" />
            )}
          </button>
        )}
      </div>

      {/* Autocomplete dropdown (portal: non viene tagliato dalla card) */}
      {listinoEnabled && showAutocomplete && autocompleteItems.length > 0 && (
        <ListinoAutocomplete
          anchorRef={descAnchorRef}
          items={autocompleteItems}
          onPick={applyFromListino}
          onDisable={disableListino}
        />
      )}

      {item.notes !== null && item.notes !== undefined && (
        <Input
          ref={itemNotesRef}
          value={item.notes}
          onChange={(e) => onUpdate({ notes: e.target.value })}
          readOnly={isViewer}
          placeholder="Note..."
          className="mt-1 h-6 text-xs bg-transparent border-none shadow-none focus-visible:ring-0 text-muted-foreground placeholder:text-muted-foreground/40"
        />
      )}
    </div>
  );

  return (
    <div ref={setNodeRef} style={dragStyle} className="@container">
      {/* ── Desktop layout (md+) ──
          Riga larga (≥ 64rem): tutto su una riga, descrizione in colonna 1fr.
          Riga stretta: la descrizione occupa TUTTA la larghezza sulla prima
          riga e i campi numerici scendono sotto, allineati alle intestazioni. */}
      {isDesktop && (
      <div className="grid grid-cols-[3rem_minmax(0,1fr)_6.5rem_5.5rem_6rem_4rem_6rem_5.5rem] gap-x-1 gap-y-1.5 px-4 py-2.5 hover:bg-muted/20 group items-start">
        {/* Drag + number */}
        <div className="flex items-center gap-1 pt-1.5">
          <GripVertical
            {...(!isViewer ? { ...attributes, ...listeners } : {})}
            className="w-3.5 h-3.5 text-muted-foreground opacity-0 group-hover:opacity-100 cursor-grab shrink-0"
          />
          <span className="font-mono text-xs text-muted-foreground tabular-nums">
            {itemNumber}
          </span>
        </div>

        {/* Description */}
        <div className="col-start-2 col-span-6 @5xl:col-span-1 min-w-0 flex">
          {descriptionBlock(false)}
        </div>

        <Select
          value={item.unitOfMeasure}
          onValueChange={(v) => onUpdate({ unitOfMeasure: v })}
          disabled={isViewer}
        >
          <SelectTrigger className={`col-start-3 h-7 text-xs border-muted ${aiLoading ? "animate-pulse" : ""}`}>
            <SelectValue />
          </SelectTrigger>
          <SelectContent>
            {UNIT_OF_MEASURES.map((um) => (
              <SelectItem key={um} value={um} className="text-xs">{um}</SelectItem>
            ))}
          </SelectContent>
        </Select>

        <Input
          type="number"
          value={item.quantity}
          onChange={(e) => onUpdate({ quantity: Number(e.target.value) || 0 })}
          disabled={isViewer}
          className="h-7 text-xs text-right tabular-nums border-muted"
          step="0.01"
        />

        <Input
          type="number"
          value={item.unitPrice}
          onChange={(e) => onUpdate({ unitPrice: Number(e.target.value) || 0 })}
          disabled={isViewer}
          className={`h-7 text-xs text-right tabular-nums border-muted ${aiLoading ? "animate-pulse" : ""}`}
          step="0.01"
        />

        <Input
          type="number"
          value={item.discount}
          onChange={(e) => onUpdate({ discount: Number(e.target.value) || 0 })}
          disabled={isViewer}
          className="h-7 text-xs text-right tabular-nums border-muted"
          step="0.5"
          min="0"
          max="100"
        />

        <div className="text-right pt-1.5">
          <span className="text-[15.5px] font-medium tabular-nums">
            {formatCurrency(item.total)}
          </span>
        </div>

        <div className="col-start-8 row-start-1 flex items-center justify-end gap-0.5 opacity-0 group-hover:opacity-100 focus-within:opacity-100">
          {item.images.length > 0 && (
            <Button
              variant="ghost"
              size="icon"
              className="h-6 w-6 relative"
              onClick={() => setShowImages(true)}
            >
              <ImageIcon className="w-3.5 h-3.5 text-muted-foreground" />
              <span className="absolute -top-0.5 -right-0.5 w-3.5 h-3.5 rounded-full bg-primary text-white text-[9px] flex items-center justify-center font-bold">
                {item.images.length}
              </span>
            </Button>
          )}
          {perms.manageQuoteImages && item.images.length === 0 && (
            <Button
              variant="ghost"
              size="icon"
              className="h-6 w-6 relative"
              onClick={() => setShowImages(true)}
            >
              <ImageIcon className="w-3.5 h-3.5 text-muted-foreground" />
            </Button>
          )}
          {!isViewer && (
            <>
              <Button
                variant="ghost"
                size="icon"
                className="h-6 w-6"
                onClick={openSaveToListino}
                title="Salva nel listino"
              >
                <BookmarkPlus className="w-3.5 h-3.5 text-muted-foreground" />
              </Button>
              <Button variant="ghost" size="icon" className="h-6 w-6" onClick={onDuplicate}>
                <Copy className="w-3.5 h-3.5 text-muted-foreground" />
              </Button>
              <Button variant="ghost" size="icon" className="h-6 w-6" onClick={onDelete}>
                <Trash2 className="w-3.5 h-3.5 text-muted-foreground hover:text-destructive" />
              </Button>
            </>
          )}
        </div>
      </div>

      )}

      {/* ── Mobile card layout (< md) ── */}
      {!isDesktop && (
      <div className="px-3 py-3 space-y-3">
        {/* Riga 1: numero voce + descrizione */}
        <div className="flex gap-2 items-start">
          <div className="flex items-center gap-1 pt-2 shrink-0">
            <GripVertical
              {...(!isViewer ? { ...attributes, ...listeners } : {})}
              className="w-4 h-4 text-muted-foreground cursor-grab touch-none"
            />
            <span className="font-mono text-xs text-muted-foreground tabular-nums">
              {itemNumber}
            </span>
          </div>
          {descriptionBlock(true)}
        </div>

        {/* Riga 2: campi numerici, ognuno con la propria etichetta */}
        <div className="grid grid-cols-4 gap-2">
          <MobileField label="U.M.">
            <Select
              value={item.unitOfMeasure}
              onValueChange={(v) => onUpdate({ unitOfMeasure: v })}
              disabled={isViewer}
            >
              <SelectTrigger className="h-11 px-2 text-[15.5px] border-muted">
                <SelectValue />
              </SelectTrigger>
              <SelectContent>
                {UNIT_OF_MEASURES.map((um) => (
                  <SelectItem key={um} value={um}>{um}</SelectItem>
                ))}
              </SelectContent>
            </Select>
          </MobileField>
          <MobileField label="Qtà">
            <Input
              type="number"
              inputMode="decimal"
              value={item.quantity}
              onChange={(e) => onUpdate({ quantity: Number(e.target.value) || 0 })}
              disabled={isViewer}
              className="h-11 px-2 text-[15.5px] text-right tabular-nums border-muted"
              placeholder="0"
              step="0.01"
            />
          </MobileField>
          <MobileField label="Prezzo €">
            <Input
              type="number"
              inputMode="decimal"
              value={item.unitPrice}
              onChange={(e) => onUpdate({ unitPrice: Number(e.target.value) || 0 })}
              disabled={isViewer}
              className="h-11 px-2 text-[15.5px] text-right tabular-nums border-muted"
              placeholder="0"
              step="0.01"
            />
          </MobileField>
          <MobileField label="Sconto %">
            <Input
              type="number"
              inputMode="decimal"
              value={item.discount}
              onChange={(e) => onUpdate({ discount: Number(e.target.value) || 0 })}
              disabled={isViewer}
              className="h-11 px-2 text-[15.5px] text-right tabular-nums border-muted"
              placeholder="0"
              step="0.5"
              min="0"
              max="100"
            />
          </MobileField>
        </div>

        {/* Riga 3: totale voce + azioni */}
        <div className="flex items-center justify-between rounded-lg bg-muted/40 px-3 py-1.5">
          <div className="min-w-0">
            <p className="text-[11px] font-medium uppercase tracking-wider text-muted-foreground">
              Totale voce
            </p>
            <span className="text-base font-semibold tabular-nums">
              {formatCurrency(item.total)}
            </span>
          </div>
          <div className="flex items-center gap-1">
            {(perms.manageQuoteImages || item.images.length > 0) && (
              <Button
                variant="ghost"
                size="icon"
                className="h-11 w-11 relative"
                onClick={() => setShowImages(true)}
              >
                <ImageIcon className="w-4 h-4 text-muted-foreground" />
                {item.images.length > 0 && (
                  <span className="absolute top-1 right-1 w-3.5 h-3.5 rounded-full bg-primary text-white text-[9px] flex items-center justify-center font-bold">
                    {item.images.length}
                  </span>
                )}
              </Button>
            )}
            {!isViewer && (
              <>
                <Button
                  variant="ghost"
                  size="icon"
                  className="h-11 w-11"
                  onClick={openSaveToListino}
                  title="Salva nel listino"
                >
                  <BookmarkPlus className="w-4 h-4 text-muted-foreground" />
                </Button>
                <Button variant="ghost" size="icon" className="h-11 w-11" onClick={onDuplicate}>
                  <Copy className="w-4 h-4 text-muted-foreground" />
                </Button>
                <Button
                  variant="ghost"
                  size="icon"
                  className="h-11 w-11 text-destructive hover:text-destructive"
                  onClick={onDelete}
                >
                  <Trash2 className="w-4 h-4" />
                </Button>
              </>
            )}
          </div>
        </div>
      </div>

      )}

      {/* ── AI Suggestion Banner ── */}
      {showAiBanner && (
        <div className="mx-4 mb-2 border border-violet-200 dark:border-violet-800 bg-violet-50/80 dark:bg-violet-950/30 rounded-lg px-3 py-2 text-xs">
          <div className="flex flex-wrap items-center gap-x-2 gap-y-1">
            <Sparkles className="w-3.5 h-3.5 text-violet-500 shrink-0" />
            <span className="text-violet-700 dark:text-violet-300 font-medium">Suggerimento AI:</span>
            <span className="text-violet-600 dark:text-violet-300 font-medium truncate max-w-[40%]" title={aiSuggestion!.shortLabel}>
              {aiSuggestion!.shortLabel}
            </span>
            <span className="text-violet-600 dark:text-violet-300">
              <strong>€{aiSuggestion!.unitPrice.toFixed(2)}</strong>/{aiSuggestion!.unitOfMeasure}
              {aiSuggestion!.suggestedQuantity != null && (
                <span className="text-violet-500"> × {aiSuggestion!.suggestedQuantity}</span>
              )}
            </span>
            <span
              className={`px-1.5 py-0.5 rounded-sm text-[11px] font-medium ${
                aiSuggestion!.priceSource === "listino"
                  ? "bg-green-100 text-green-700 dark:bg-green-900/40 dark:text-green-300"
                  : aiSuggestion!.priceSource === "storico"
                  ? "bg-blue-100 text-blue-700 dark:bg-blue-900/40 dark:text-blue-300"
                  : "bg-amber-100 text-amber-700 dark:bg-amber-900/40 dark:text-amber-300"
              }`}
            >
              {SOURCE_LABELS[aiSuggestion!.priceSource]}
            </span>

            <button
              type="button"
              onClick={() => setSuggestionExpanded((v) => !v)}
              className="flex items-center gap-0.5 text-violet-500 hover:text-violet-700 dark:hover:text-violet-300"
              title="Perché questo prezzo?"
            >
              <Info className="w-3 h-3" /> Perché?
              <ChevronDown className={`w-3 h-3 transition-transform ${suggestionExpanded ? "rotate-180" : ""}`} />
            </button>

            <div className="flex gap-1 ml-auto">
              <Button
                size="sm"
                variant="outline"
                className="h-6 text-xs px-2 border-violet-300 text-violet-700 hover:bg-violet-100 dark:border-violet-700 dark:text-violet-300 dark:hover:bg-violet-900/40"
                onClick={() => applySuggestion(false)}
              >
                <CheckCircle2 className="w-3 h-3 mr-1" /> Applica
              </Button>
              <Button
                size="sm"
                variant="ghost"
                className="h-6 text-xs px-2 text-muted-foreground"
                onClick={() => { setSuggestionIgnored(true); setAiSuggestion(null); setSuggestionExpanded(false); }}
              >
                Ignora
              </Button>
              <Button
                size="sm"
                variant="ghost"
                className="h-6 w-6 p-0 text-muted-foreground"
                onClick={disableAiSuggestions}
                title="Non suggerire più prezzi mentre scrivo (riattivabile da Impostazioni)"
                aria-label="Disattiva suggerimenti di prezzo"
              >
                <EyeOff className="w-3 h-3" />
              </Button>
            </div>
          </div>

          {/* Tendina spiegazione */}
          {suggestionExpanded && (
            <div className="mt-2 pt-2 border-t border-violet-200/70 dark:border-violet-800/70 space-y-1.5 text-violet-700 dark:text-violet-300">
              <p className="leading-snug">{aiSuggestion!.reasoning}</p>
              {aiSuggestion!.priceRange && (
                <p className="text-[12px] text-violet-500">
                  Intervallo prezzi: €{aiSuggestion!.priceRange.min.toFixed(2)} – €{aiSuggestion!.priceRange.max.toFixed(2)} · affidabilità{" "}
                  <strong>
                    {aiSuggestion!.confidence === "high" ? "alta" : aiSuggestion!.confidence === "medium" ? "media" : "bassa"}
                  </strong>
                </p>
              )}
              <div className="flex items-center gap-2 pt-0.5">
                <span className="text-[12px] text-violet-500">Descrizione estesa disponibile:</span>
                <button
                  type="button"
                  onClick={() => applySuggestion(true)}
                  className="text-[12px] underline text-violet-600 dark:text-violet-300 hover:text-violet-800"
                  title={aiSuggestion!.improvedDescription}
                >
                  applica versione completa
                </button>
              </div>
            </div>
          )}
        </div>
      )}

      {showImages && (
        <ImageUploader
          item={item}
          quoteId={quoteId}
          onClose={() => setShowImages(false)}
          onUpdate={(images) => onUpdate({ images })}
        />
      )}

      {showSaveModal && (
        <SaveToListinoModal
          item={item}
          categories={listinoCategories}
          onClose={() => setShowSaveModal(false)}
          onSaved={() => setShowSaveModal(false)}
        />
      )}
    </div>
  );
}
