const L = require('fs').readFileSync('bot.js', 'utf8').split('\n');
let d = 0;
for (let i = 0; i < L.length; i++) {
  const s = L[i].replace(/\/\/.*$/, '').replace(/'[^']*'/g, '').replace(/`[^`]*`/g, '').replace(/"[^"]*"/g, '');
  for (const c of s) { if (c === '{') d++; else if (c === '}') d--; }
  if (i + 1 > 330 && i + 1 < 1680) {
    if (i + 1 >= 1080 && i + 1 <= 1145) console.log(i + 1, 'd=' + d, L[i].slice(0, 60));
  }
}
