import 'dotenv/config';
import express from 'express';
import cors from 'cors';

import pool from './config/database.js';

import authRoutes from './routes/authRoutes.js';
import { parkingRoutes } from './routes/parkingRoutes.js';
import datChoRoutes from './routes/dat-cho.js';
import xeRoutes from './routes/xe.js';
import sepayRoutes from './routes/sepay.js';

const app = express();

const PORT = process.env.PORT || 3000;

// =========================================
// MIDDLEWARE
// =========================================

app.use(cors());

// Webhook SePay cần nhận dữ liệu JSON gốc.
// Phải đặt trước express.json().
app.use(
    '/api/sepay/webhook',
    express.raw({
        type: 'application/json',
    }),
    sepayRoutes
);

// Các API còn lại
app.use(express.json());

// =========================================
// KIỂM TRA KẾT NỐI DATABASE
// =========================================

app.get('/api/health', async (req, res) => {
    try {
        await pool.query('SELECT 1');

        return res.json({
            success: true,
            message: 'Backend và PostgreSQL đã kết nối thành công',
            database: 'Connected',
            server_time: new Date().toISOString(),
        });
    } catch (error) {
        console.error('Lỗi database:', error);

        return res.status(500).json({
            success: false,
            message: 'Không thể kết nối database',
        });
    }
});

// =========================================
// ĐĂNG KÝ CÁC API
// =========================================

// Xác thực
app.use('/api/auth', authRoutes);

// Bãi xe
app.use('/api/bai-xe', parkingRoutes);

// Phương tiện
app.use('/api/xe', xeRoutes);

// Đặt chỗ
app.use('/api/dat-cho', datChoRoutes);

// =========================================
// XỬ LÝ ĐƯỜNG DẪN KHÔNG TỒN TẠI
// =========================================

app.use((req, res) => {
    return res.status(404).json({
        success: false,
        message: 'API không tồn tại',
    });
});

// =========================================
// XỬ LÝ LỖI CHUNG
// =========================================

app.use((error, req, res, next) => {
    console.error('Lỗi server:', error.message);

    return res.status(error.status || 500).json({
        success: false,
        message: 'Đã xảy ra lỗi trên máy chủ.',
    });
});

// =========================================
// KHỞI ĐỘNG SERVER
// =========================================

app.listen(PORT, () => {
    console.log(`Server đang chạy tại cổng ${PORT}`);
    console.log(`http://localhost:${PORT}`);
    console.log(
        `Webhook SePay: http://localhost:${PORT}/api/sepay/webhook`
    );
});