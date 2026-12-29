/**
 * Arabic letters join across elements: «بيع» in one link with «اتصال» in the next, and no space between them, are drawn
 * as one long word. Finds such neighbours in a page's HTML. Used by tests only.
 */
interface Element { tag: string; classes: string[]; children: (Element | string)[] }

const VOID = /^(area|br|col|hr|img|input|link|meta|source)$/;

const classesOf = (attributes: string) => (/class="([^"]*)"/.exec(attributes)?.[1] ?? '').split(' ');

const staysOpen = (tag: string, attributes: string) => !VOID.test(tag) && !attributes.endsWith('/');

/** Reads one piece of the page: text, the end of an element or the start of one. `open` holds the elements around it. */
function readPiece(open: Element[], [piece, closing, tag, attributes]: RegExpMatchArray): void {
  const { children } = open[open.length - 1];
  if (!tag) return void children.push(piece);
  if (closing) return void open.pop();

  const element: Element = { tag, classes: classesOf(attributes), children: [] };
  children.push(element);
  if (staysOpen(tag, attributes)) open.push(element);
}

/** The page as a tree, well enough to know who stands beside whom. */
function treeOf(html: string): Element {
  const root: Element = { tag: 'root', classes: [], children: [] };
  const open = [root];
  for (const piece of html.matchAll(/<(\/?)([\w-]+)([^>]*)>|[^<]+/g)) readPiece(open, piece);
  return root;
}

const textOf = (node: Element | string): string => (typeof node === 'string' ? node : node.children.map(textOf).join(''));

const INLINE_TAG = /^(a|span|bdi|strong|b|q|em)$/;
const OWN_BOX = /^(block|flex|grid|inline-(block|flex|grid)|absolute|fixed|hidden|sr-only)$/;
const LAYS_OUT = /^(flex|grid|inline-flex|inline-grid)$/;
/** A card on a phone that is a cell of a table on a computer. */
const NOT_ON_A_COMPUTER = /^(md|lg):(block|table-cell)$/;

const hasClass = ({ classes }: Element, kind: RegExp) => classes.some((c) => kind.test(c));

/** Text, or an element that stands in the line of text like a word. */
function isInLine(node: Element | string): boolean {
  if (typeof node === 'string') return true;
  return INLINE_TAG.test(node.tag) && !hasClass(node, OWN_BOX);
}

/** Letters that join with the one after them. */
const JOINS_NEXT = /[بتثجحخسشصضطظعغفقكلمنهيئ]$/;
const ARABIC_START = /^[\u0620-\u064A]/;

const touch = (one: Element | string, next: Element | string) =>
  [isInLine(one), isInLine(next), JOINS_NEXT.test(textOf(one)), ARABIC_START.test(textOf(next))].every(Boolean);

/** «بيع|اتصال» for every two neighbours that would be drawn as one word. */
const joinedIn = ({ children }: Element) =>
  children.slice(1).flatMap((next, i) => (touch(children[i], next) ? [`${textOf(children[i])}|${textOf(next)}`] : []));

/** «بيع|اتصال» for every two words that would be drawn as one. */
export function joinedWords(html: string): string[] {
  const found: string[] = [];
  const visit = (element: Element) => {
    const isLaidOut = hasClass(element, LAYS_OUT) && !hasClass(element, NOT_ON_A_COMPUTER);
    if (!isLaidOut) found.push(...joinedIn(element));
    for (const child of element.children) if (typeof child !== 'string') visit(child);
  };
  visit(treeOf(html.replace(/<!--[\s\S]*?-->/g, '')));
  return found;
}
