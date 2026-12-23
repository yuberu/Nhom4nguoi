
import nodemailer from 'nodemailer';

const transporter = nodemailer.createTransport({
  service: 'gmail',
  auth: {
    user: process.env.SMTP_USER,
    pass: process.env.SMTP_APP_PASSWORD,
  },
});

/**
 * Gửi mã OTP đặt lại mật khẩu.
 * @param {string} email Email người nhận.
 * @param {string} otp Mã OTP 6 chữ số.
 */
export async function guiOtpDatLaiMatKhau(email, otp) {
  if (!process.env.SMTP_USER || !process.env.SMTP_APP_PASSWORD) {
    throw new Error('Chưa cấu hình SMTP trong file .env');
  }

  const info = await transporter.sendMail({
    from: `"${process.env.SMTP_FROM || 'Parking Client'}" <${process.env.SMTP_USER}>`,
    to: email,
    subject: 'Mã OTP đặt lại mật khẩu - Parking Client',
    text: `Mã OTP của bạn là ${otp}. Mã có hiệu lực trong 5 phút. Không chia sẻ mã này với bất kỳ ai.`,
    html: `
      <div style="font-family: Arial, sans-serif; max-width: 500px; margin: auto;">
        <h2 style="color: #3046A5;">Parking Client</h2>
        <p>Bạn vừa yêu cầu đặt lại mật khẩu.</p>
        <p>Mã OTP của bạn:</p>
        <div style="font-size: 32px; font-weight: bold; letter-spacing: 8px;
                    color: #3046A5; padding: 16px 0;">
          ${otp}
        </div>
        <p>Mã OTP có hiệu lực trong <strong>5 phút</strong>.</p>
        <p>Nếu bạn không thực hiện yêu cầu này, hãy bỏ qua email.</p>
        <hr>
        <small>Đây là email tự động từ Parking Client.</small>
      </div>
    `,
  });

  return info.messageId;
}
