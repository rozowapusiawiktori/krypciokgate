// Diagnostyka puli kont Cloudflare (bez sekretów)
const m = require("mongoose");

(async () => {
	await m.connect("mongodb://127.0.0.1:27017/banita", { serverSelectionTimeoutMS: 5000 });
	const db = m.connection.db;
	const docs = await db.collection("botconfig").find({ key: /^cf_/ }).toArray();
	for (const d of docs) {
		let v = String(d.value);
		if (d.key === "cf_accounts") {
			try {
				const arr = JSON.parse(v);
				v = arr.map((a, i) => `#${i + 1} ${a.email} (key ${String(a.key).slice(0, 8)}…)`).join(" | ");
			} catch (e) { v = "PARSE_ERR"; }
		}
		console.log(`${d.key} = ${v}`);
	}
	if (!docs.length) console.log("brak kluczy cf_ w botconfig");
	process.exit(0);
})().catch((e) => {
	console.error("ERR", e.message);
	process.exit(1);
});
