const pool = require('./config/database');

// Truy vấn PostgreSQL
function query(text, params = []) {
  return pool.query(text, params);
}

// Thực hiện giao dịch PostgreSQL
async function giaoDich(callback) {
  const client = await pool.connect();

  try {
    await client.query('BEGIN');

    const result = await callback(client);

    await client.query('COMMIT');

    return result;
  } catch (error) {
    await client.query('ROLLBACK');
    throw error;
  } finally {
    client.release();
  }
}

module.exports = {
  query,
  giaoDich,
};