const L = require('fs').readFileSync('bot.js', 'utf8').split('\n');
let d = 0;
for (let i = 0; i < L.length; i++) {
  const before = d;
  const s = L[i].replace(/\/\/.*$/, '').replace(/'[^']*'/g, '').replace(/`[^`]*`/g, '').replace(/"[^"]*"/g, '');
  for (const c of s) { if (c === '{') d++; else if (c === '}') d--; }
  if ((before === 0 && d === 1) || (before === 1 && d === 0)) {
    console.log('LINE', i + 1, before + '->' + d, '::', L[i].slice(0, 70));
  }
}
