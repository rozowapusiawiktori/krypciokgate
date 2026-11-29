// Test: czy dodanie domeny działa na nowym koncie (token) przez ten sam kod co bot.
require('dotenv').config({ path: '/opt/krypciokgate/banita.env' });
const dns = require('/opt/krypciokgate/node_modules/axios');
const axios = dns;

const KEY = process.env.CLOUDFLARE_API_KEY;
const API = 'https://api.cloudflare.com/client/v4';

(async () => {
	const h = { Authorization: `Bearer ${KEY}`, 'Content-Type': 'application/json' };
	const acc = await axios.get(`${API}/accounts`, { headers: h });
	const account = acc.data?.result?.[0]?.id;
	console.log('account id:', account);
	const domain = `probe${Date.now()}.sbs`;
	const res = await axios.post(`${API}/zones`, {
		name: domain,
		jump_start: true,
		account: { id: account },
	}, { headers: h });
	const z = res.data.result;
	console.log('utworzono:', z.name);
	console.log('NS:', (z.name_servers || []).join(', '));
	console.log('status:', z.status);
	await axios.delete(`${API}/zones/${z.id}`, { headers: h });
	console.log('usunieto testowa strefe');
})().catch((e) => {
	console.error('BLAD:', e.response?.data?.errors || e.message);
	process.exit(1);
});
