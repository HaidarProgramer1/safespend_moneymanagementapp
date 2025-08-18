const functions = require("firebase-functions");
const admin = require("firebase-admin");

admin.initializeApp();

// Cron job jalan setiap hari jam 08:00 WIB
exports.dailyCheckHutangPiutang = functions.pubsub.schedule("every day 08:00").timeZone("Asia/Jakarta").onRun(async (context) => {
    const today = new Date();
    today.setHours(0, 0, 0, 0);

    console.log("Menjalankan pengecekan hutang & piutang...");

    // Ambil data hutang & piutang
    const hutangSnapshot = await admin.firestore().collection("hutang").get();
    const piutangSnapshot = await admin.firestore().collection("piutang").get();

    const allData = [...hutangSnapshot.docs, ...piutangSnapshot.docs];

    for (let doc of allData) {
        const data = doc.data();
        const tanggalAkhir = data.tanggal_akhir.toDate();
        const selisihHari = Math.ceil((tanggalAkhir - today) / (1000 * 60 * 60 * 24));

        const jumlah = data.jumlah || 0;
        let totalBayar = 0;

        Object.keys(data).forEach(key => {
            if (key.startsWith("bayar") && typeof data[key].jumlah === "number") {
                totalBayar += data[key].jumlah;
            }
        });

        const sisa = jumlah - totalBayar;

        if (sisa > 0 && selisihHari <= 1) {
            console.log(`Mendeteksi ${doc.id} sisa ${sisa} mendekati tenggat (${selisihHari} hari)`);

            const userId = data.user_id;
            const userDoc = await admin.firestore().collection("users").doc(userId).get();
            const fcmToken = userDoc.data().fcmToken;

            if (fcmToken) {
                const jenisTransaksi = (hutangSnapshot.docs.some(h => h.id === doc.id)) ? "Hutang" : "Piutang";

                await admin.messaging().send({
                    token: fcmToken,
                    notification: {
                        title: `⚠️ WARNING ${jenisTransaksi} Belum Lunas`,
                        body: `Sisa ${jenisTransaksi} mendekati jatuh tempo. Segera lunasi.`,
                    },
                    android: { priority: "high" }
                });

                console.log(`Notifikasi dikirim ke user ${userId}`);
            }
        }
    }

    console.log("Pengecekan selesai ✅");
    return null;
});
