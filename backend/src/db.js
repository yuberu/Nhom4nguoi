const { Pool } = require('pg');

const pool = new Pool({
    connectionString: process.env.DATABASE_URL,
    ssl: { rejectUnauthorized: false }, // bắt buộc với Supabase trên Render
    max: 5,
});

// Kiểm tra kết nối khi khởi động
pool.connect()
    .then(client => {
        console.log('Kết nối database thành công');
        client.release();
    })
    .catch(err => {
        console.error('Lỗi kết nối database:', err.message);
    });

const query = (text, params) => pool.query(text, params);

const giaoDich = async(callback) => {
    const client = await pool.connect();
    try {
        await client.query('BEGIN');
        const result = await callback(client);
        await client.query('COMMIT');
        return result;
    } catch (err) {
        await client.query('ROLLBACK');
        throw err;
    } finally {
        client.release();
    }
};

module.exports = { pool, query, giaoDich };