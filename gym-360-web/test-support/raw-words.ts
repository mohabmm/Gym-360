import { readFileSync, readdirSync, statSync } from 'node:fs';
import { join, relative } from 'node:path';
import * as ts from 'typescript';

/** Attributes a person never reads. */
const NOT_READ = /^(className|class|id|key|href|src|type|name|value|variant|size|role|dir|lang|htmlFor|target|rel|method|action|accept|mode|inputMode|autoComplete|pattern|scope|viewBox|fill|stroke\w*|d|x\w*|y\w*|cx|cy|r|width|height|offset|stop\w*|gradientId|data\w*|barClass|\w*Class|color|strokeDasharray|tab|side|app|format|align|layout|orientation|position|theme|preserveAspectRatio|xmlns|as|step|min|max|flag|job|data-testid|aria-labelledby|featureCode|searchColumn|requiredPlan|accessorKey|resource|points|clipPath|font\w*|text\w*|dominant\w*|vector\w*|form|tone|nameKey|aria-hidden|aria-modal|aria-live|aria-haspopup)$/;

/** Calls whose sentence is read by a person. */
const SAID = /(^|\.)(success|error|info|warning|message|confirm|alert|setError|setFormError|setProblem|fail|apiErrorMessage)$/;

const WORD = /[A-Za-z]{2,}/;

const NOT_PAGES = new Set(['node_modules', '__tests__', 'api']);

function filesOf(folder: string): string[] {
  return readdirSync(folder).flatMap((name) => {
    const path = join(folder, name);
    if (statSync(path).isDirectory()) return NOT_PAGES.has(name) ? [] : filesOf(path);
    return /\.tsx?$/.test(name) ? [path] : [];
  });
}

const textOf = (node: ts.Node): string => {
  if (ts.isStringLiteral(node) || ts.isNoSubstitutionTemplateLiteral(node)) return node.text;
  if (ts.isTemplateExpression(node)) return [node.head.text, ...node.templateSpans.map((s) => s.literal.text)].join(' ');
  return '';
};

/** The strings an expression can come out as: both sides of a choice, not what is compared. */
function outcomes(node: ts.Expression | undefined): string[] {
  if (!node) return [];
  if (ts.isParenthesizedExpression(node)) return outcomes(node.expression);
  if (ts.isConditionalExpression(node)) return [...outcomes(node.whenTrue), ...outcomes(node.whenFalse)];
  if (ts.isBinaryExpression(node)) return /[|&?]{2}|\+/.test(node.operatorToken.getText()) ? [...outcomes(node.left), ...outcomes(node.right)] : [];
  return [textOf(node)];
}

/** Inside a table of words, `en: {…}`, whose other half is the Arabic. */
function inWordsTable(node: ts.Node): boolean {
  if (!node.parent) return false;
  const { parent } = node;
  if (ts.isPropertyAssignment(parent) && parent.name.getText() === 'en') return true;
  return inWordsTable(parent);
}

/** Names of columns, tabs and choices kept in lists: { header: 'Member' }, { label: 'All' }. */
const NAMED = /^(label|header|title|description|placeholder|subtitle|hint|text)$/;

const textIn = (node: ts.Node) => (ts.isJsxText(node) ? [node.text] : []);

const shownIn = (node: ts.Node) => (ts.isJsxExpression(node) && !ts.isJsxAttribute(node.parent) ? outcomes(node.expression) : []);

function attributeIn(node: ts.Node): string[] {
  if (!ts.isJsxAttribute(node) || NOT_READ.test(node.name.getText())) return [];
  const value = node.initializer;
  if (!value) return [];
  return ts.isJsxExpression(value) ? outcomes(value.expression) : [textOf(value)];
}

const calledWith = (node: ts.Node) => (ts.isCallExpression(node) && SAID.test(node.expression.getText()) ? node.arguments.flatMap((a) => outcomes(a)) : []);

function namedIn(node: ts.Node): string[] {
  if (!ts.isPropertyAssignment(node) || !NAMED.test(node.name.getText())) return [];
  return inWordsTable(node) ? [] : outcomes(node.initializer);
}

const saidBy = (node: ts.Node) => [textIn, shownIn, attributeIn, calledWith, namedIn].flatMap((read) => read(node));

/** Words written straight into the pages in Latin letters, so an Arabic page would show them in English. */
export function rawWords(site: string, folders: string[], allowed: RegExp): string[] {
  const found: string[] = [];
  for (const file of folders.flatMap((folder) => filesOf(join(site, folder)))) {
    const source = ts.createSourceFile(file, readFileSync(file, 'utf8'), ts.ScriptTarget.Latest, true, file.endsWith('x') ? ts.ScriptKind.TSX : ts.ScriptKind.TS);
    const visit = (node: ts.Node) => {
      for (const said of saidBy(node)) {
        const left = said.replace(/&\w+;/g, ' ').replace(allowed, ' ');
        if (WORD.test(left)) found.push(`${relative(site, file)}:${source.getLineAndCharacterOfPosition(node.getStart()).line + 1} ${said.trim().replace(/\s+/g, ' ')}`);
      }
      ts.forEachChild(node, visit);
    };
    visit(source);
  }
  return found;
}
