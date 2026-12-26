import { Router } from 'express';

import {
    layDanhSachBaiXe,
    layChiTietBaiXe,
} from '../controllers/parkingController.js';

const router = Router();

router.get('/', layDanhSachBaiXe);
router.get('/:id', layChiTietBaiXe);

export { router as parkingRoutes };