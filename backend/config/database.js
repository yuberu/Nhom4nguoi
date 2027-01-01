require('dotenv').config({ quiet: true });

const { Pool } = require('pg');

const databaseUrl = process.env.DATABASE_URL;

if (!databaseUrl) {
  throw new Error(
    'Không tìm thấy DATABASE_URL trong file .env'
  );
}

const pool = new Pool({
  connectionString: databaseUrl,

  ssl: {
    rejectUnauthorized: false,
  },

  connectionTimeoutMillis: 10000,
});

pool.on('error', (error) => {
  console.error(
    'Lỗi kết nối PostgreSQL:',
    error.message
  );

  console.error('Mã lỗi:', error.code);
});

module.exports = pool;