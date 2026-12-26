import { Router } from 'express';

import {
    dangKy,
    dangNhap,
    layThongTinCaNhan,
} from '../controllers/authController.js';

import { xacThuc } from '../middleware/authMiddleware.js';

const router = Router();

router.post('/register', dangKy);
router.post('/login', dangNhap);
router.get('/me', xacThuc, layThongTinCaNhan);

export default router;