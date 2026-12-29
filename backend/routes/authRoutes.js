const router = require('express').Router();

const {
  dangKy,
  dangNhap,
  layThongTinCaNhan,
} = require('../controllers/authController');

const { xacThuc } = require('../middleware/authMiddleware');

router.post('/register', dangKy);
router.post('/login', dangNhap);
router.get('/me', xacThuc, layThongTinCaNhan);

module.exports = router;