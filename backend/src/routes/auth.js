import express from 'express';

import {
  dangKy,
  dangNhap,
  layThongTinCaNhan,
  quenMatKhau,
  xacThucOtp,
  datLaiMatKhau,
} from '../controllers/authController.js';

import { xacThuc } from '../middleware/auth.js';

const router = express.Router();

router.post('/dang-ky', dangKy);
router.post('/dang-nhap', dangNhap);
router.get('/me', xacThuc, layThongTinCaNhan);

router.post('/quen-mat-khau', quenMatKhau);
router.post('/xac-thuc-otp', xacThucOtp);
router.post('/dat-lai-mat-khau', datLaiMatKhau);

export default router;