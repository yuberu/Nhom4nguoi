require('dotenv').config({ quiet: true });

const { Pool } = require('pg');

const pool = new Pool({
  connectionString: process.env.DATABASE_URL,
  ssl: {
    rejectUnauthorized: false,
  },
});

pool.on('error', (error) => {
  console.error('Lỗi kết nối PostgreSQL:', error.message);
});

module.exports = pool;