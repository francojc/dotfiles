/**
 * Vim-mode editor extension for Pi
 *
 * Composes with other editor extensions: wraps whatever editor factory is
 * already installed (e.g. Omarchy's footer.ts PlaceEditor) and patches vim
 * behaviour onto that instance instead of replacing it.
 *
 * Modes: Normal / Insert (starts in Insert)
 *
 * Mode switching
 *   i / I    Insert before cursor / at line start
 *   a / A    Append after cursor / at line end
 *   o / O    Open line below / above (keeps indentation) and insert
 *   v / V    Visual (charwise) / Visual Line
 *   Esc      Insert → Normal. In Normal: cancels a pending operator, else
 *            passes through (abort agent, etc.). With autocomplete open,
 *            Esc closes it and stays in Insert.
 *
 * Motions (Normal)
 *   h l j k  Left / right / down / up
 *   w W      Next word / WORD start (crosses lines)
 *   b B      Previous word / WORD start (crosses lines)
 *   0 $      Line start / last char
 *
 * Operators (Normal)
 *   x        Delete char
 *   D / C    Delete / change to line end
 *   d{w,W,b,B,0,$}  dd   Delete motion / whole line (linewise)
 *   c{w,W,b,B,0,$}  cc   Change motion / whole line
 *   y{w,W,b,B,0,$}  yy   Yank motion / whole line (linewise)
 *   p / P    Paste after / before cursor (linewise: below / above line)
 *   u        Undo
 *   Unknown motion after an operator cancels it.
 *
 * Visual / Visual Line
 *   Motions as in Normal (j/k stay inside the prompt, no history jump)
 *   o        Jump to other end of selection
 *   y        Yank selection          Y   Yank lines
 *   d x      Delete selection        D X Delete lines
 *   c s      Change selection        C S Change lines
 *   p        Replace selection with register (replaced text goes to register)
 *   P        Replace selection, keep register
 *   ~ u U    Toggle / lower / upper case
 *   v V      Switch kind, or exit if already in it
 *   Esc      Back to Normal
 *
 * ctrl+g still opens the prompt in $EDITOR (pi built-in) from any mode.
 *
 * Deleted/yanked text also goes to Pi's kill ring, so ctrl+y in Insert
 * mode pastes it too.
 */

import { CustomEditor, type ExtensionAPI } from "@earendil-works/pi-coding-agent";
import { matchesKey, truncateToWidth, visibleWidth } from "@earendil-works/pi-tui";

const SEQ = { up: "\x1b[A", down: "\x1b[B" } as const;

type Mode = "normal" | "insert" | "visual" | "vline";
type Operator = "d" | "c" | "y";

// pi-tui Editor members present at runtime but not in public types.
// Verified against pi 1.8.0; checked at startup by missingInternals().
interface EditorInternals {
  state: { lines: string[]; cursorLine: number; cursorCol: number };
  getText(): string;
  setCursorCol(col: number): void;
  pushUndoSnapshot(): void;
  insertTextAtCursor(text: string): void;
  undo(): void;
  exitHistoryBrowsing?(): void;
  isShowingAutocomplete?(): boolean;
  layoutText(width: number): LayoutLine[];
  onChange?: (text: string) => void;
  // push() dereferences opts unconditionally – always pass it.
  killRing: { push(text: string, opts: { prepend: boolean; accumulate: boolean }): void; peek(): string | undefined };
  lastAction: string | null;
  tui?: { requestRender(): void };
}

interface LayoutLine { text: string; hasCursor: boolean; cursorPos?: number }
interface Pos { line: number; col: number }

const REQUIRED_FNS = ["getText", "setCursorCol", "pushUndoSnapshot", "insertTextAtCursor", "undo", "layoutText"] as const;

/** Names of missing internals (empty = compatible). */
export function missingInternals(editor: object): string[] {
  const e = editor as Record<string, any>;
  const missing: string[] = REQUIRED_FNS.filter((k) => typeof e[k] !== "function");
  if (!Array.isArray(e.state?.lines)) missing.push("state");
  if (typeof e.killRing?.push !== "function" || typeof e.killRing?.peek !== "function") missing.push("killRing");
  return missing;
}

// ── vim word classes ─────────────────────────────────────────────────────────
// 0 = whitespace, 1 = word char (Unicode letters/digits/_ – accents count),
// 2 = punctuation. WORD motions (W/B) treat every non-blank as class 1.
const WORD_CHAR = /[\p{L}\p{N}\p{M}_]/u;
const cls = (ch: string | undefined, big: boolean): number =>
  ch === undefined || /\s/.test(ch) ? 0 : big || WORD_CHAR.test(ch) ? 1 : 2;

/** Vim `w` target on the same line (may equal text.length). */
export function nextWordStart(text: string, col: number, big: boolean): number {
  let i = col;
  const c = cls(text[i], big);
  if (c > 0) while (i < text.length && cls(text[i], big) === c) i++;
  while (i < text.length && cls(text[i], big) === 0) i++;
  return i;
}

/** End of the current word, no trailing blanks (vim `cw` special case). */
export function wordEnd(text: string, col: number, big: boolean): number {
  let i = col;
  const c = cls(text[i], big);
  while (i < text.length && cls(text[i], big) === c) i++;
  return i;
}

/** Vim `b` target on the same line. */
export function prevWordStart(text: string, col: number, big: boolean): number {
  let i = col;
  while (i > 0 && cls(text[i - 1], big) === 0) i--;
  if (i > 0) {
    const c = cls(text[i - 1], big);
    while (i > 0 && cls(text[i - 1], big) === c) i--;
  }
  return i;
}

const firstNonBlank = (text: string): number => text.length - text.trimStart().length;
const charLen = (text: string, col: number): number => {
  const cp = text.codePointAt(col);
  return cp === undefined ? 0 : cp > 0xffff ? 2 : 1;
};

const SEL_END = "\x1b[49m";
const SEL_FALLBACK = "\x1b[48;5;239m";

export interface VimOptions {
  /** ANSI background-start for the selection; read on every render. */
  selectionBg?: () => string;
}

/**
 * Insert selection highlight codes into wrapped layout lines.
 * Chunks of one logical line concatenate back to that line, so we can map
 * each chunk to its column range. cursorPos is shifted past inserted codes
 * so pi's fake cursor still lands on a real character.
 */
export function highlightLayout(
  layout: LayoutLine[], lines: string[], sel: { start: Pos; end: Pos; linewise: boolean }, bg: string,
): LayoutLine[] {
  let li = 0;
  let offset = 0;
  return layout.map((chunk) => {
    const logical = li;
    const from = offset;
    const to = from + chunk.text.length;
    offset = to;
    if (offset >= (lines[li] ?? "").length) { li++; offset = 0; }

    if (logical < sel.start.line || logical > sel.end.line) return chunk;
    const lineLen = (lines[logical] ?? "").length;
    let s = sel.linewise || logical > sel.start.line ? 0 : sel.start.col;
    let e = sel.linewise || logical < sel.end.line ? lineLen : sel.end.col;
    s = Math.max(s, from) - from;
    e = Math.min(e, to) - from;

    // Empty line inside the selection: show one highlighted cell.
    if (chunk.text.length === 0) {
      return chunk.hasCursor ? chunk : { ...chunk, text: `${bg} ${SEL_END}` };
    }
    if (e <= s) return chunk;

    const t = chunk.text;
    const text = t.slice(0, s) + bg + t.slice(s, e) + SEL_END + t.slice(e);
    let cursorPos = chunk.cursorPos;
    if (cursorPos !== undefined) {
      if (cursorPos >= s) cursorPos += bg.length;
      if (cursorPos >= e + bg.length) cursorPos += SEL_END.length;
    }
    return { ...chunk, text, cursorPos };
  });
}

/** Patch vim behaviour onto an existing editor instance. */
export function attachVim<T extends CustomEditor>(editor: T, opts: VimOptions = {}): T {
  const ed = editor as unknown as EditorInternals;
  const origHandle = editor.handleInput.bind(editor);
  const origRender = editor.render.bind(editor);
  const origLayout = ed.layoutText.bind(editor);

  let mode: Mode = "insert";
  let pending: Operator | null = null;
  let register: { text: string; linewise: boolean } | null = null;
  let anchor: Pos = { line: 0, col: 0 };
  const isVisual = () => mode === "visual" || mode === "vline";

  // Always read ed.state fresh: history navigation replaces the object.
  const st = () => ed.state;
  const line = () => st().lines[st().cursorLine] ?? "";
  const col = () => st().cursorCol;
  const lastCol = () => Math.max(0, line().length - 1);
  const redraw = () => ed.tui?.requestRender();

  const setMode = (m: Mode) => {
    if (m === "normal" && mode === "insert" && col() > 0) ed.setCursorCol(col() - 1); // vim: Esc steps left
    if ((m === "visual" || m === "vline") && !isVisual()) anchor = { line: st().cursorLine, col: col() };
    if (m === "normal" && col() > lastCol()) ed.setCursorCol(lastCol());
    mode = m;
    pending = null;
    redraw();
  };

  const setRegister = (text: string, linewise: boolean) => {
    if (!text && !linewise) return;
    register = { text, linewise };
    ed.killRing.push(text, { prepend: false, accumulate: false });
    ed.lastAction = null;
  };

  /** Run a buffer mutation with one undo step and a change notification. */
  const edit = (mutate: () => void) => {
    ed.exitHistoryBrowsing?.();
    ed.pushUndoSnapshot();
    ed.lastAction = null;
    mutate();
    ed.onChange?.(ed.getText());
    redraw();
  };

  /** Delete [start, end) on the current line into the register. */
  const cut = (start: number, end: number) => {
    if (end <= start) return;
    const text = line();
    setRegister(text.slice(start, end), false);
    edit(() => {
      st().lines[st().cursorLine] = text.slice(0, start) + text.slice(end);
      ed.setCursorCol(start);
    });
  };

  /** Range [start, end) on the current line for a motion, or null. */
  const range = (motion: string, op: Operator): [number, number] | null => {
    const text = line();
    const c = col();
    const big = motion === "W" || motion === "B";
    switch (motion) {
      case "w": case "W":
        // vim: cw on a non-blank acts like ce (keeps trailing space)
        return [c, op === "c" && cls(text[c], big) !== 0 ? wordEnd(text, c, big) : nextWordStart(text, c, big)];
      case "b": case "B": return [prevWordStart(text, c, big), c];
      case "0": return [0, c];
      case "$": return [c, text.length];
      default: return null;
    }
  };

  const linewise = (op: Operator) => {
    const s = st();
    const text = line();
    setRegister(text, true);
    if (op === "y") return;
    edit(() => {
      if (op === "d" && s.lines.length > 1) {
        s.lines.splice(s.cursorLine, 1);
        s.cursorLine = Math.min(s.cursorLine, s.lines.length - 1);
        ed.setCursorCol(firstNonBlank(line()));
      } else {
        s.lines[s.cursorLine] = "";
        ed.setCursorCol(0);
      }
    });
    if (op === "c") setMode("insert");
  };

  const applyOperator = (op: Operator, motion: string) => {
    if (motion === op) return linewise(op); // dd / cc / yy
    const r = range(motion, op);
    if (!r) return; // unknown motion cancels
    if (op === "y") {
      setRegister(line().slice(r[0], r[1]), false);
      return;
    }
    cut(r[0], r[1]);
    if (op === "c") setMode("insert");
    else if (col() > lastCol()) ed.setCursorCol(lastCol());
  };

  const paste = (after: boolean) => {
    const reg = register ?? { text: ed.killRing.peek() ?? "", linewise: false };
    if (!reg.text && !reg.linewise) return;
    if (reg.linewise) {
      edit(() => {
        const s = st();
        const at = s.cursorLine + (after ? 1 : 0);
        s.lines.splice(at, 0, ...reg.text.split("\n"));
        s.cursorLine = at;
        ed.setCursorCol(firstNonBlank(line()));
      });
      return;
    }
    if (after && line().length > 0) ed.setCursorCol(col() + charLen(line(), col()));
    ed.insertTextAtCursor(reg.text); // own undo snapshot, handles newlines
    if (col() > 0) ed.setCursorCol(col() - 1); // vim: cursor on last pasted char
    redraw();
  };

  const wordMotion = (forward: boolean, big: boolean) => {
    const s = st();
    if (forward) {
      const target = nextWordStart(line(), col(), big);
      if (target >= line().length && s.cursorLine < s.lines.length - 1) {
        s.cursorLine++;
        ed.setCursorCol(firstNonBlank(line()));
      } else {
        ed.setCursorCol(Math.min(target, lastCol()));
      }
    } else {
      const atStart = line().slice(0, col()).trim() === "";
      if (atStart && s.cursorLine > 0) {
        s.cursorLine--;
        ed.setCursorCol(prevWordStart(line(), line().length, big));
      } else {
        ed.setCursorCol(prevWordStart(line(), col(), big));
      }
    }
    redraw();
  };

  const vertical = (seq: string) => {
    origHandle(seq);
    if (col() > lastCol()) ed.setCursorCol(lastCol());
  };

  /** Logical line move that never leaves the prompt (no history browsing). */
  const moveLine = (delta: number) => {
    const s = st();
    const target = Math.max(0, Math.min(s.lines.length - 1, s.cursorLine + delta));
    if (target === s.cursorLine) return;
    const c = col();
    s.cursorLine = target;
    ed.setCursorCol(Math.min(c, lastCol()));
    redraw();
  };

  // o / O: open a line, keep indentation, enter insert.
  const openLine = (below: boolean) => {
    const indent = line().slice(0, firstNonBlank(line()));
    edit(() => {
      const s = st();
      const at = s.cursorLine + (below ? 1 : 0);
      s.lines.splice(at, 0, indent);
      s.cursorLine = at;
      ed.setCursorCol(indent.length);
    });
    mode = "insert";
    pending = null;
    redraw();
  };

  // Visual mode: ordered selection; charwise end is exclusive (covers end char).
  const selection = (linewise = mode === "vline") => {
    const s = st();
    const clampPos = (p: Pos): Pos => {
      const l = Math.max(0, Math.min(s.lines.length - 1, p.line));
      return { line: l, col: Math.max(0, Math.min(p.col, (s.lines[l] ?? "").length)) };
    };
    const a = clampPos(anchor);
    const b = clampPos({ line: s.cursorLine, col: s.cursorCol });
    const [start, end] = a.line < b.line || (a.line === b.line && a.col <= b.col) ? [a, b] : [b, a];
    const endLine = s.lines[end.line] ?? "";
    return { start, end: { line: end.line, col: end.col + charLen(endLine, end.col) }, linewise };
  };
  type Sel = ReturnType<typeof selection>;

  const selectedText = (sel: Sel): string => {
    const ls = st().lines;
    if (sel.linewise) return ls.slice(sel.start.line, sel.end.line + 1).join("\n");
    if (sel.start.line === sel.end.line) return (ls[sel.start.line] ?? "").slice(sel.start.col, sel.end.col);
    return [
      (ls[sel.start.line] ?? "").slice(sel.start.col),
      ...ls.slice(sel.start.line + 1, sel.end.line),
      (ls[sel.end.line] ?? "").slice(0, sel.end.col),
    ].join("\n");
  };

  /**
   * Replace the selection with `text` in one undo step (register untouched).
   * keepLine: linewise selection is emptied to one blank line (for `S`/`cc`).
   */
  const replaceSelection = (sel: Sel, text: string, textLinewise: boolean, keepLine = false) => {
    edit(() => {
      const s = st();
      if (sel.linewise) {
        const repl = keepLine ? [""] : textLinewise || text !== "" ? text.split("\n") : [];
        s.lines.splice(sel.start.line, sel.end.line - sel.start.line + 1, ...repl);
        if (s.lines.length === 0) s.lines.push("");
        s.cursorLine = Math.min(sel.start.line, s.lines.length - 1);
        ed.setCursorCol(firstNonBlank(line()));
        return;
      }
      const before = (s.lines[sel.start.line] ?? "").slice(0, sel.start.col);
      const after = (s.lines[sel.end.line] ?? "").slice(sel.end.col);
      const ins = textLinewise ? `\n${text}\n` : text;
      const parts = (before + ins + after).split("\n");
      s.lines.splice(sel.start.line, sel.end.line - sel.start.line + 1, ...parts);
      const insParts = ins.split("\n");
      s.cursorLine = sel.start.line + insParts.length - 1;
      const endCol = (insParts.length === 1 ? before.length : 0) + insParts[insParts.length - 1]!.length;
      ed.setCursorCol(text ? Math.max(0, endCol - 1) : sel.start.col);
    });
  };

  const changeCase = (sel: Sel, fn: (c: string) => string) => {
    edit(() => {
      const s = st();
      for (let l = sel.start.line; l <= sel.end.line; l++) {
        const t = s.lines[l] ?? "";
        const a = sel.linewise || l > sel.start.line ? 0 : sel.start.col;
        const b = sel.linewise || l < sel.end.line ? t.length : sel.end.col;
        s.lines[l] = t.slice(0, a) + fn(t.slice(a, b)) + t.slice(b);
      }
      s.cursorLine = sel.start.line;
      ed.setCursorCol(sel.linewise ? 0 : sel.start.col);
    });
  };
  const toggleCase = (t: string) =>
    [...t].map((c) => (c === c.toUpperCase() ? c.toLowerCase() : c.toUpperCase())).join("");

  const visualOp = (key: string): boolean => {
    const sel = selection(mode === "vline" || "YDXCS".includes(key));
    switch (key) {
      case "y": case "Y":
        setRegister(selectedText(sel), sel.linewise);
        st().cursorLine = sel.start.line;
        ed.setCursorCol(sel.linewise ? Math.min(col(), lastCol()) : sel.start.col);
        mode = "normal";
        break;
      case "d": case "x": case "D": case "X":
        setRegister(selectedText(sel), sel.linewise);
        replaceSelection(sel, "", false);
        mode = "normal";
        if (col() > lastCol()) ed.setCursorCol(lastCol());
        break;
      case "c": case "s": case "C": case "S":
        setRegister(selectedText(sel), sel.linewise);
        replaceSelection(sel, "", false, true);
        if (!sel.linewise) ed.setCursorCol(sel.start.col);
        mode = "insert";
        break;
      case "p": case "P": {
        const reg = register ?? { text: ed.killRing.peek() ?? "", linewise: false };
        const replaced = selectedText(sel);
        replaceSelection(sel, reg.text, reg.linewise);
        if (key === "p") setRegister(replaced, sel.linewise);
        mode = "normal";
        break;
      }
      case "~": changeCase(sel, toggleCase); mode = "normal"; break;
      case "u": changeCase(sel, (t) => t.toLowerCase()); mode = "normal"; break;
      case "U": changeCase(sel, (t) => t.toUpperCase()); mode = "normal"; break;
      case "o": {
        const cur = { line: st().cursorLine, col: col() };
        st().cursorLine = Math.min(anchor.line, st().lines.length - 1);
        ed.setCursorCol(anchor.col);
        anchor = cur;
        break;
      }
      default: return false;
    }
    redraw();
    return true;
  };

  // Highlight the selection by decorating the editor's own wrapped layout.
  ed.layoutText = (width: number): LayoutLine[] => {
    const layout = origLayout(width);
    if (!isVisual()) return layout;
    let bg = SEL_FALLBACK;
    try { bg = opts.selectionBg?.() || SEL_FALLBACK; } catch { /* theme lookup failed */ }
    return highlightLayout(layout, st().lines, selection(), bg);
  };

  editor.handleInput = (data: string): void => {
    if (matchesKey(data, "escape")) {
      if (mode === "insert") {
        if (ed.isShowingAutocomplete?.()) origHandle(data);
        else setMode("normal");
      } else if (pending) {
        pending = null;
        redraw();
      } else if (isVisual()) {
        mode = "normal";
        redraw();
      } else {
        origHandle(data); // abort agent / app-level escape
      }
      return;
    }

    if (mode === "insert") {
      origHandle(data);
      return;
    }

    // ── Normal mode ──────────────────────────────────────────────────────────
    if (isVisual()) {
      if (data === "v" || data === "V") {
        const want: Mode = data === "v" ? "visual" : "vline";
        mode = mode === want ? "normal" : want;
        redraw();
        return;
      }
      if (visualOp(data)) return;
      switch (data) {
        case "h": if (col() > 0) ed.setCursorCol(col() - 1); redraw(); return;
        case "l": if (col() < lastCol()) ed.setCursorCol(col() + charLen(line(), col())); redraw(); return;
        case "j": moveLine(1); return;
        case "k": moveLine(-1); return;
        case "w": wordMotion(true, false); return;
        case "W": wordMotion(true, true); return;
        case "b": wordMotion(false, false); return;
        case "B": wordMotion(false, true); return;
        case "0": ed.setCursorCol(0); redraw(); return;
        case "$": ed.setCursorCol(lastCol()); redraw(); return;
        default:
          // Printables ignored; control keys leave visual and pass through
          // (enter submits, ctrl+g opens $EDITOR, ctrl+c clears, ...).
          if (data.length === 1 && data.charCodeAt(0) >= 32) return;
          mode = "normal";
          origHandle(data);
          redraw();
          return;
      }
    }

    if (pending) {
      const op = pending;
      pending = null;
      applyOperator(op, data);
      redraw();
      return;
    }

    switch (data) {
      case "i": setMode("insert"); return;
      case "I": ed.setCursorCol(firstNonBlank(line())); setMode("insert"); return;
      case "a": if (line().length > 0) ed.setCursorCol(col() + charLen(line(), col())); setMode("insert"); return;
      case "A": ed.setCursorCol(line().length); setMode("insert"); return;
      case "o": openLine(true); return;
      case "O": openLine(false); return;
      case "v": setMode("visual"); return;
      case "V": setMode("vline"); return;

      case "h": if (col() > 0) ed.setCursorCol(col() - 1); redraw(); return;
      case "l": if (col() < lastCol()) ed.setCursorCol(col() + charLen(line(), col())); redraw(); return;
      case "j": vertical(SEQ.down); return;
      case "k": vertical(SEQ.up); return;
      case "w": wordMotion(true, false); return;
      case "W": wordMotion(true, true); return;
      case "b": wordMotion(false, false); return;
      case "B": wordMotion(false, true); return;
      case "0": ed.setCursorCol(0); redraw(); return;
      case "$": ed.setCursorCol(lastCol()); redraw(); return;

      case "x": {
        cut(col(), col() + charLen(line(), col()));
        if (col() > lastCol()) ed.setCursorCol(lastCol());
        return;
      }
      case "D": applyOperator("d", "$"); return;
      case "C": applyOperator("c", "$"); return;

      case "d": case "c": case "y": pending = data; redraw(); return;

      case "p": paste(true); return;
      case "P": paste(false); return;
      case "u": ed.undo(); redraw(); return;

      default:
        // Drop printable keys; pass control sequences (enter, ctrl+c, ...).
        if (data.length === 1 && data.charCodeAt(0) >= 32) return;
        origHandle(data);
    }
  };

  editor.render = (width: number): string[] => {
    const lines = origRender(width);
    if (lines.length === 0) return lines;
    const label =
      mode === "normal" ? (pending ? ` NORMAL [${pending}] ` : " NORMAL ")
      : mode === "visual" ? " VISUAL "
      : mode === "vline" ? " V-LINE "
      : " INSERT ";
    // With autocomplete open the last rows are the list, not the border.
    if (ed.isShowingAutocomplete?.()) return lines;
    const idx = lines.length - 1;
    if (visibleWidth(lines[idx]!) >= label.length) {
      lines[idx] = truncateToWidth(lines[idx]!, width - label.length, "") + label;
    }
    return lines;
  };

  return editor;
}

const VIM_BASE = Symbol.for("pi.vim-editor.base");
type EditorFactory = (tui: any, theme: any, kb: any) => CustomEditor;
type VimFactory = EditorFactory & { [VIM_BASE]?: EditorFactory | null };

export default function (pi: ExtensionAPI) {
  pi.on("session_start", (_event, ctx) => {
    if (!ctx.hasUI) return;
    // Defer so other session_start handlers (Omarchy footer.ts) install their
    // editor first; then wrap whatever is there.
    setTimeout(() => {
      // Never wrap ourselves (e.g. factory surviving /new or /resume).
      let previous = ctx.ui.getEditorComponent() as VimFactory | undefined;
      while (previous?.[VIM_BASE] !== undefined) previous = previous[VIM_BASE] ?? undefined;
      const factory: VimFactory = (tui, theme, kb) => {
        const base = previous?.(tui, theme, kb) ?? new CustomEditor(tui, theme, kb);
        const missing = missingInternals(base);
        if (missing.length) {
          ctx.ui.notify(`vim-editor disabled: editor internals missing (${missing.join(", ")})`, "warning");
          return base;
        }
        return attachVim(base, {
          selectionBg: () => ctx.ui.theme.getBgAnsi("selectedBg"),
        });
      };
      factory[VIM_BASE] = previous ?? null;
      ctx.ui.setEditorComponent(factory);
    }, 0);
  });
}
