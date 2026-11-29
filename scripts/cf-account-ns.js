// Listuje konta z puli CF i sprawdza, ktore konto ma strefe + jakie NS przydziela.
require('dotenv').config({ path: '/opt/krypciokgate/banita.env' });
const mongoose = require('/opt/krypciokgate/node_modules/mongoose');
const axios = require('/opt/krypciokgate/node_modules/axios');

const API = 'https://api.cloudflare.com/client/v4';
const DOMAIN = process.argv[2] || 'allegrolokalnie-oferta6423453.sbs';

(async () => {
	await mongoose.connect(process.env.MONGODB_URI || process.env.MONGO_URL);
	const cfg = mongoose.connection.collection('botconfig');
	const doc = await cfg.findOne({ key: 'cf_accounts' });
	let list = [];
	try { list = JSON.parse(doc?.value || '[]'); } catch {}
	const envPair = process.env.CLOUDFLARE_EMAIL && process.env.CLOUDFLARE_API_KEY
		? [{ email: process.env.CLOUDFLARE_EMAIL, key: process.env.CLOUDFLARE_API_KEY }] : [];
	const accounts = [...list, ...envPair].filter((a) => a?.email && a?.key);
	console.log('Kont w puli:', accounts.length);

	for (const a of accounts) {
		const h = { 'X-Auth-Email': a.email, 'X-Auth-Key': a.key };
		try {
			const res = await axios.get(`${API}/zones?name=${DOMAIN}`, { headers: h });
			const z = res.data?.result?.[0];
			const other = await axios.get(`${API}/zones?per_page=1`, { headers: h });
			const anyZone = other.data?.result?.[0];
			console.log(`${a.email} -> strefa ${DOMAIN}: ${z ? 'JEST ' + z.id + ' status=' + z.status : 'brak'}; probne NS na koncie: ${anyZone?.name_servers?.join(',') || '-'}`);
		} catch (e) {
			console.log(`${a.email} -> BLAD: ${e.response?.data?.errors?.[0]?.message || e.message}`);
		}
	}
	process.exit(0);
})().catch((e) => { console.error('FATAL', e.message); process.exit(1); });
