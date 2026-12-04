// phonemize 1.1.0 emits 100,844 top-level lexical variables for its English
// dictionary. Hermes cannot encode that many registers. Preserve every entry
// as JSON data instead. Fail closed if the upstream module shape changes.
const fs = require('fs');
const path = require('path');
const {parse} = require('@babel/parser');
const dir = path.dirname(require.resolve('phonemize'));
for (const extension of ['cjs', 'mjs']) {
  const file = path.join(dir, `en-g2p.${extension}`);
  const source = fs.readFileSync(file, 'utf8');
  if (source.includes('/* windowmoew-hermes-dictionary */')) continue;
  const ast = parse(source, {sourceType: 'unambiguous'});
  const literals = ast.program.body.find(n => n.type === 'VariableDeclaration' && n.declarations.length > 10000);
  if (!literals) throw new Error('Unexpected phonemize dictionary format');
  const values = new Map();
  const readString = n => {
    if (n.type === 'StringLiteral') return n.value;
    if (n.type === 'TemplateLiteral' && !n.expressions.length) return n.quasis[0].value.cooked;
    throw new Error(`Unexpected dictionary value: ${n.type}`);
  };
  for (const d of literals.declarations) values.set(d.id.name, readString(d.init));
  const dictionary = ast.program.body.flatMap(n => n.declarations || []).find(d => d.init?.type === 'ObjectExpression' && d.init.properties.length > 10000);
  if (!dictionary) throw new Error('Dictionary object not found');
  const result = Object.create(null);
  for (const p of dictionary.init.properties) {
    if (p.type !== 'ObjectProperty' || p.computed) throw new Error('Unexpected dictionary property');
    const key = p.key.type === 'Identifier' ? p.key.name : p.key.value;
    const value = p.value.type === 'Identifier' ? values.get(p.value.name) : readString(p.value);
    if (typeof value !== 'string') throw new Error(`Missing pronunciation: ${key}`);
    result[key] = value;
  }
  const namespace = ast.program.body.flatMap(n => n.declarations || []).find(d =>
    d.init?.type === 'CallExpression' && d.init.arguments[0]?.type === 'ObjectExpression' && d.init.arguments[0].properties.length > 10000);
  if (!namespace) throw new Error('Dictionary namespace not found');
  const named = Object.create(null);
  const references = [];
  for (const p of namespace.init.arguments[0].properties) {
    const key = p.key.type === 'Identifier' ? p.key.name : p.key.value;
    if (key === '__proto__') continue;
    if (p.value.type === 'Identifier' && p.value.name === dictionary.id.name) {
      references.push(`${JSON.stringify(key)}:${dictionary.id.name}`);
    } else {
      const value = p.value.type === 'Identifier' ? values.get(p.value.name) : readString(p.value);
      if (typeof value !== 'string') throw new Error(`Missing namespace value: ${key}`);
      named[key] = value;
    }
  }
  const namespaceReplacement = `Object.freeze(Object.assign(Object.create(null),JSON.parse(${JSON.stringify(JSON.stringify(named))}),{${references.join(',')}}))`;
  const replacement = `JSON.parse(${JSON.stringify(JSON.stringify(result))})`;
  const edits = [
    {start: namespace.init.start, end: namespace.init.end, value: namespaceReplacement},
    {start: literals.start, end: literals.end, value: '/* windowmoew-hermes-dictionary */'},
    {start: dictionary.init.start, end: dictionary.init.end, value: replacement},
  ].sort((a,b) => b.start-a.start);
  let output = source;
  for (const e of edits) output = output.slice(0,e.start)+e.value+output.slice(e.end);
  fs.writeFileSync(file, output);
  console.log(`Preserved ${Object.keys(result).length} dictionary entries in ${extension}`);
}
