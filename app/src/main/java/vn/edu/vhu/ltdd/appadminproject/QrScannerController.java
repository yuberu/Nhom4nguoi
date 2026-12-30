package vn.edu.vhu.ltdd.appadminproject;

import android.annotation.SuppressLint;
import android.content.Context;
import android.os.Build;
import android.os.VibrationEffect;
import android.os.Vibrator;
import android.os.VibratorManager;

import androidx.annotation.NonNull;
import androidx.annotation.OptIn;
import androidx.camera.core.Camera;
import androidx.camera.core.CameraSelector;
import androidx.camera.core.ExperimentalGetImage;
import androidx.camera.core.ImageAnalysis;
import androidx.camera.core.ImageProxy;
import androidx.camera.core.Preview;
import androidx.camera.lifecycle.ProcessCameraProvider;
import androidx.camera.view.PreviewView;
import androidx.core.content.ContextCompat;
import androidx.lifecycle.LifecycleOwner;

import com.google.common.util.concurrent.ListenableFuture;
import com.google.mlkit.vision.barcode.BarcodeScanner;
import com.google.mlkit.vision.barcode.BarcodeScannerOptions;
import com.google.mlkit.vision.barcode.BarcodeScanning;
import com.google.mlkit.vision.barcode.common.Barcode;
import com.google.mlkit.vision.common.InputImage;

import java.util.Locale;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

public class QrScannerController {

    public interface OnQrDetectedListener {
        void onQrDetected(String rawValue);
        void onScannerError(String message);
    }

    private static final long DEDUP_WINDOW_MS = 2500L;

    private final Context context;
    private final LifecycleOwner lifecycleOwner;
    private final PreviewView previewView;
    private final OnQrDetectedListener listener;

    private final ExecutorService analysisExecutor = Executors.newSingleThreadExecutor();
    private final BarcodeScanner barcodeScanner = BarcodeScanning.getClient(
            new BarcodeScannerOptions.Builder()
                    .setBarcodeFormats(Barcode.FORMAT_QR_CODE)
                    .build()
    );

    private ProcessCameraProvider cameraProvider;
    private Camera camera;
    private boolean useFrontCamera = false;
    private boolean torchEnabled = false;
    private boolean paused = false;

    private String lastCode = "";
    private long lastScanAt = 0L;

    public QrScannerController(
            @NonNull Context context,
            @NonNull LifecycleOwner lifecycleOwner,
            @NonNull PreviewView previewView,
            @NonNull OnQrDetectedListener listener
    ) {
        this.context = context.getApplicationContext();
        this.lifecycleOwner = lifecycleOwner;
        this.previewView = previewView;
        this.listener = listener;
    }

    public void start() {
        paused = false;
        ListenableFuture<ProcessCameraProvider> future = ProcessCameraProvider.getInstance(context);
        future.addListener(() -> {
            try {
                cameraProvider = future.get();
                bindCamera();
            } catch (Exception e) {
                listener.onScannerError("Không mở được camera: " + e.getMessage());
            }
        }, ContextCompat.getMainExecutor(context));
    }

    private void bindCamera() {
        if (cameraProvider == null) return;

        Preview preview = new Preview.Builder().build();
        preview.setSurfaceProvider(previewView.getSurfaceProvider());

        ImageAnalysis analysis = new ImageAnalysis.Builder()
                .setBackpressureStrategy(ImageAnalysis.STRATEGY_KEEP_ONLY_LATEST)
                .build();
        analysis.setAnalyzer(analysisExecutor, this::analyzeFrame);

        CameraSelector selector = useFrontCamera
                ? CameraSelector.DEFAULT_FRONT_CAMERA
                : CameraSelector.DEFAULT_BACK_CAMERA;

        try {
            cameraProvider.unbindAll();
            camera = cameraProvider.bindToLifecycle(lifecycleOwner, selector, preview, analysis);
            if (camera.getCameraInfo().hasFlashUnit()) {
                camera.getCameraControl().enableTorch(torchEnabled);
            }
        } catch (Exception e) {
            listener.onScannerError("Lỗi gắn camera: " + e.getMessage());
        }
    }

    @OptIn(markerClass = ExperimentalGetImage.class)
    private void analyzeFrame(@NonNull ImageProxy imageProxy) {
        if (paused || imageProxy.getImage() == null) {
            imageProxy.close();
            return;
        }
        InputImage image = InputImage.fromMediaImage(
                imageProxy.getImage(),
                imageProxy.getImageInfo().getRotationDegrees()
        );

        barcodeScanner.process(image)
                .addOnSuccessListener(barcodes -> {
                    if (paused) return;
                    for (Barcode barcode : barcodes) {
                        String raw = barcode.getRawValue();
                        if (raw == null) continue;
                        String clean = raw.trim().toUpperCase(Locale.ROOT);
                        if (clean.isEmpty()) continue;

                        long now = System.currentTimeMillis();
                        if (clean.equals(lastCode) && (now - lastScanAt) < DEDUP_WINDOW_MS) {
                            break;
                        }
                        lastCode = clean;
                        lastScanAt = now;

                        vibrateOnce();
                        ContextCompat.getMainExecutor(context).execute(() -> listener.onQrDetected(clean));
                        break;
                    }
                })
                .addOnCompleteListener(task -> imageProxy.close());
    }

    public boolean toggleTorch() {
        torchEnabled = !torchEnabled;
        if (camera != null && camera.getCameraInfo().hasFlashUnit()) {
            camera.getCameraControl().enableTorch(torchEnabled);
        }
        return torchEnabled;
    }

    public boolean switchCamera() {
        useFrontCamera = !useFrontCamera;
        torchEnabled = false;
        bindCamera();
        return useFrontCamera;
    }

    public void setPaused(boolean paused) {
        this.paused = paused;
    }

    public void resetDedup() {
        lastCode = "";
        lastScanAt = 0L;
    }

    public void release() {
        paused = true;
        try {
            if (cameraProvider != null) cameraProvider.unbindAll();
        } catch (Exception ignored) { }
        try {
            barcodeScanner.close();
        } catch (Exception ignored) { }
        analysisExecutor.shutdown();
    }

    @SuppressLint("MissingPermission")
    @SuppressWarnings("deprecation")
    private void vibrateOnce() {
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                VibratorManager vm = (VibratorManager) context.getSystemService(Context.VIBRATOR_MANAGER_SERVICE);
                if (vm != null) {
                    Vibrator v = vm.getDefaultVibrator();
                    v.vibrate(VibrationEffect.createOneShot(60, VibrationEffect.DEFAULT_AMPLITUDE));
                }
            } else {
                Vibrator v = (Vibrator) context.getSystemService(Context.VIBRATOR_SERVICE);
                if (v != null) {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        v.vibrate(VibrationEffect.createOneShot(60, VibrationEffect.DEFAULT_AMPLITUDE));
                    } else {
                        v.vibrate(60L);
                    }
                }
            }
        } catch (Exception ignored) { }
    }
}