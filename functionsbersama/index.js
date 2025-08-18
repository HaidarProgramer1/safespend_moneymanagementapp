const functions = require("firebase-functions");
const nodemailer = require("nodemailer");

// Ganti dengan email Gmail kamu
const gmailEmail = "YOUR_EMAIL@gmail.com";
const gmailPassword = "vicr peju aujp wvex"; // app password dari Gmail

const transporter = nodemailer.createTransport({
  service: "gmail",
  auth: {
    user: gmailEmail,
    pass: gmailPassword,
  },
});

// Function kirim email verifikasi
exports.sendVerificationEmail = functions.https.onCall(async (data, context) => {
  const {toEmail, code} = data;

  // Validasi input
  if (!toEmail || !code) {
    throw new functions.https.HttpsError(
        "invalid-argument",
        "Email dan kode harus diisi.",
    );
  }

  const mailOptions = {
    from: gmailEmail,
    to: toEmail,
    subject: "Kode Verifikasi Akun Bersama",
    text: `Kode verifikasi Anda adalah: ${code}`,
  };

  try {
    await transporter.sendMail(mailOptions);
    return {success: true};
  } catch (error) {
    console.error("Error sending email:", error);
    throw new functions.https.HttpsError("unknown", error.message);
  }
});
