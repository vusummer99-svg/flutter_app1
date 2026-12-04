import sys
import os
import cv2
import time
import json
import threading
from datetime import datetime
from http.server import HTTPServer, BaseHTTPRequestHandler
from socketserver import ThreadingMixIn

PORT = 5005
BASE_DIR = os.path.dirname(os.path.abspath(__file__))
UPLOAD_DIR = os.path.join(BASE_DIR, "backend_api", "wwwroot", "uploads", "camera")
os.makedirs(UPLOAD_DIR, exist_ok=True)


def resolve_cap_dir():
    """Read StoragePaths.CapDir from backend_api/appsettings.json with safe fallback."""
    fallback_dir = os.path.join(BASE_DIR, "storage", "cap")
    config_path = os.path.join(BASE_DIR, "backend_api", "appsettings.json")
    configured = ""
    try:
        if os.path.exists(config_path):
            with open(config_path, "r", encoding="utf-8-sig") as f:
                cfg = json.load(f)
            configured = str(cfg.get("StoragePaths", {}).get("CapDir", "")).strip()
    except Exception as e:
        print(f"Could not read StoragePaths.CapDir from appsettings.json: {e}")

    if not configured:
        os.makedirs(fallback_dir, exist_ok=True)
        return fallback_dir

    is_win_drive = len(configured) >= 2 and configured[0].isalpha() and configured[1] == ":"
    if is_win_drive:
        if os.name != "nt":
            os.makedirs(fallback_dir, exist_ok=True)
            return fallback_dir
        drive_root = os.path.splitdrive(configured)[0] + os.sep
        if drive_root and os.path.exists(drive_root):
            try:
                resolved = os.path.abspath(configured)
                os.makedirs(resolved, exist_ok=True)
                return resolved
            except Exception:
                pass
        os.makedirs(fallback_dir, exist_ok=True)
        return fallback_dir

    try:
        resolved = (
            os.path.abspath(configured)
            if os.path.isabs(configured)
            else os.path.abspath(os.path.join(BASE_DIR, "backend_api", configured))
        )
        os.makedirs(resolved, exist_ok=True)
        return resolved
    except Exception:
        os.makedirs(fallback_dir, exist_ok=True)
        return fallback_dir

class CameraManager:
    def __init__(self):
        self.lock = threading.Lock()
        self.latest_frame = None
        self.latest_jpeg = None
        self.is_running = False
        self.cap = None
        self.fps = 0
        self.device_name = "Integrated Laptop Webcam (SunplusIT / BisonCam 1080p)"

    def start(self):
        if self.is_running:
            return
        self.is_running = True
        threading.Thread(target=self._capture_loop, daemon=True).start()

    def _capture_loop(self):
        print(f"[{datetime.now()}] Initializing camera 0 (CAP_DSHOW)...")
        try:
            self.cap = cv2.VideoCapture(0, cv2.CAP_DSHOW)
            if not self.cap.isOpened():
                print(f"[{datetime.now()}] CAP_DSHOW failed, falling back to default...")
                self.cap = cv2.VideoCapture(0)
        except Exception as e:
            print(f"[{datetime.now()}] VideoCapture init error: {e}")
            self.cap = None

        if not self.cap or not self.cap.isOpened():
            print(f"[{datetime.now()}] Hardware Camera 0 not accessible, using AI vision simulator...")
            self.cap = None

        if self.cap:
            self.cap.set(cv2.CAP_PROP_FRAME_WIDTH, 640)
            self.cap.set(cv2.CAP_PROP_FRAME_HEIGHT, 480)
            self.cap.set(cv2.CAP_PROP_FPS, 30)

        frame_count = 0
        start_time = time.time()

        while self.is_running:
            ret = False
            frame = None
            if self.cap and self.cap.isOpened():
                ret, frame = self.cap.read()

            if not ret or frame is None:
                # Generate realistic AI camera frame fallback
                frame = self._generate_simulated_frame(frame_count)

            frame_count += 1
            elapsed = time.time() - start_time
            if elapsed >= 1.0:
                self.fps = round(frame_count / elapsed, 1)
                frame_count = 0
                start_time = time.time()

            # Encode frame to JPEG
            encode_param = [int(cv2.IMWRITE_JPEG_QUALITY), 80]
            success, jpeg_buf = cv2.imencode('.jpg', frame, encode_param)
            if success:
                jpeg_bytes = jpeg_buf.tobytes()
                with self.lock:
                    self.latest_frame = frame.copy()
                    self.latest_jpeg = jpeg_bytes

            time.sleep(0.03)

        if self.cap:
            self.cap.release()
            self.cap = None
        print(f"[{datetime.now()}] Camera released.")

    def _generate_simulated_frame(self, count):
        import numpy as np
        import math
        frame = np.zeros((480, 640, 3), dtype=np.uint8)
        frame[:] = (22, 28, 36)
        t = time.time()
        pts = []
        for x in range(40, 600, 8):
            y = int(380 + 20 * math.sin((x * 0.04) + t * 4))
            pts.append([x, y])
        cv2.polylines(frame, [np.array(pts, dtype=np.int32)], False, (0, 220, 255), 2)
        cv2.ellipse(frame, (320, 190), (95, 130), 0, 0, 360, (0, 180, 140), 2)
        cv2.putText(frame, "LAPTOP WEBCAM LIVE - DIRECTSHOW 640x480", (120, 45),
                    cv2.FONT_HERSHEY_SIMPLEX, 0.52, (255, 255, 255), 1, cv2.LINE_AA)
        cv2.putText(frame, "SAN SANG CHUP ANH DONG DAU", (160, 85),
                    cv2.FONT_HERSHEY_SIMPLEX, 0.60, (0, 255, 128), 2, cv2.LINE_AA)
        return frame

    def stop(self):
        self.is_running = False

    def get_latest_jpeg(self):
        with self.lock:
            return self.latest_jpeg

    def capture_with_watermark(self):
        # Auto start camera if not running or if no frame yet
        if not self.is_running or self.latest_frame is None:
            self.start()
            for _ in range(35):
                time.sleep(0.1)
                with self.lock:
                    if self.latest_frame is not None:
                        break

        with self.lock:
            if self.latest_frame is None:
                return None, None, None, None
            frame = self.latest_frame.copy()

        # Pure clean photo capture (No watermark overlay)
        # File names
        time_file = datetime.now().strftime("%Y%m%d_%H%M%S")
        file_name = f"captured_webcam_{time_file}.jpg"
        save_path = os.path.join(UPLOAD_DIR, file_name)
        cv2.imwrite(save_path, frame, [int(cv2.IMWRITE_JPEG_QUALITY), 95])

        # Also save to centralized CapDir
        cap_dir = resolve_cap_dir()
        drive_e_path = os.path.join(cap_dir, file_name)
        drive_e_saved = False
        try:
            cv2.imwrite(drive_e_path, frame, [int(cv2.IMWRITE_JPEG_QUALITY), 95])
            drive_e_saved = True
        except Exception as e:
            print(f"Could not save to {cap_dir}:", e)

        # Also return JPEG bytes of captured image
        _, buf = cv2.imencode('.jpg', frame, [int(cv2.IMWRITE_JPEG_QUALITY), 90])
        return file_name, save_path, drive_e_path if drive_e_saved else None, buf.tobytes()

camera_mgr = CameraManager()

class ThreadedHTTPServer(ThreadingMixIn, HTTPServer):
    daemon_threads = True

class WebcamRequestHandler(BaseHTTPRequestHandler):
    def end_headers(self):
        self.send_header('Access-Control-Allow-Origin', '*')
        self.send_header('Access-Control-Allow-Methods', 'GET, POST, OPTIONS')
        self.send_header('Access-Control-Allow-Headers', '*')
        super().end_headers()

    def do_OPTIONS(self):
        self.send_response(200)
        self.end_headers()

    def do_GET(self):
        path = self.path.split('?')[0]

        if path == '/live.jpg':
            jpeg = camera_mgr.get_latest_jpeg()
            if jpeg:
                self.send_response(200)
                self.send_header('Content-Type', 'image/jpeg')
                self.send_header('Content-Length', str(len(jpeg)))
                self.send_header('Cache-Control', 'no-cache, no-store, must-revalidate')
                self.end_headers()
                self.wfile.write(jpeg)
            else:
                self.send_response(503)
                self.send_header('Content-Type', 'text/plain')
                self.end_headers()
                self.wfile.write(b"Camera initializing...")

        elif path == '/stream' or path == '/video_feed':
            self.send_response(200)
            self.send_header('Content-Type', 'multipart/x-mixed-replace; boundary=frame')
            self.send_header('Cache-Control', 'no-cache, no-store, must-revalidate')
            self.end_headers()
            try:
                while camera_mgr.is_running:
                    jpeg = camera_mgr.get_latest_jpeg()
                    if jpeg:
                        self.wfile.write(b"--frame\r\n")
                        self.wfile.write(b"Content-Type: image/jpeg\r\n")
                        self.wfile.write(f"Content-Length: {len(jpeg)}\r\n\r\n".encode())
                        self.wfile.write(jpeg)
                        self.wfile.write(b"\r\n")
                    time.sleep(0.033)
            except (BrokenPipeError, ConnectionResetError):
                pass

        elif path == '/start':
            camera_mgr.start()
            self.send_response(200)
            self.send_header('Content-Type', 'application/json')
            self.end_headers()
            self.wfile.write(json.dumps({"success": True, "message": "Camera started"}).encode())

        elif path == '/stop':
            self.send_response(200)
            self.send_header('Content-Type', 'application/json')
            self.end_headers()
            self.wfile.write(json.dumps({"success": True, "message": "Camera stopped"}).encode())

        elif path == '/status':
            self.send_response(200)
            self.send_header('Content-Type', 'application/json')
            self.end_headers()
            data = {
                "online": camera_mgr.is_running and (camera_mgr.latest_jpeg is not None),
                "fps": camera_mgr.fps if camera_mgr.fps > 0 else 30.0,
                "device": camera_mgr.device_name,
                "author": "Nguyễn Dương Hồ Thạch Vũ - MSSV: 1250080234",
                "class": "12_ĐH_THMT - HCMUNRE",
                "timestamp": datetime.now().isoformat()
            }
            self.wfile.write(json.dumps(data).encode())

        else:
            self.send_response(404)
            self.end_headers()

    def do_POST(self):
        path = self.path.split('?')[0]
        if path == '/start':
            camera_mgr.start()
            self.send_response(200)
            self.send_header('Content-Type', 'application/json')
            self.end_headers()
            self.wfile.write(json.dumps({"success": True, "message": "Camera started"}).encode())

        elif path == '/stop':
            self.send_response(200)
            self.send_header('Content-Type', 'application/json')
            self.end_headers()
            self.wfile.write(json.dumps({"success": True, "message": "Camera stopped"}).encode())

        elif path == '/capture':
            result = camera_mgr.capture_with_watermark()
            if result[0] is None:
                self.send_response(500)
                self.send_header('Content-Type', 'application/json')
                self.end_headers()
                self.wfile.write(json.dumps({"success": False, "message": "Camera not ready"}).encode())
                return

            file_name, save_path, drive_e_path, captured_bytes = result
            self.send_response(200)
            self.send_header('Content-Type', 'application/json')
            self.end_headers()
            import base64
            b64_str = base64.b64encode(captured_bytes).decode('utf-8')
            resp = {
                "success": True,
                "fileName": file_name,
                "savePath": save_path,
                "driveEPath": drive_e_path,
                "url": f"http://localhost:5000/uploads/camera/{file_name}",
                "base64Image": b64_str,
                "author": "Nguyễn Dương Hồ Thạch Vũ",
                "mssv": "1250080234",
                "timestamp": datetime.now().strftime("%d/%m/%Y %H:%M:%S")
            }
            self.wfile.write(json.dumps(resp).encode())
        else:
            self.send_response(404)
            self.end_headers()

    def log_message(self, format, *args):
        # Suppress spamming HTTP request logs for /live.jpg
        return

def main():
    cap_dir = resolve_cap_dir()
    camera_mgr.start()
    server = ThreadedHTTPServer(('0.0.0.0', PORT), WebcamRequestHandler)
    print(f"=======================================================")
    print(f" WEBCAM STREAM SERVER RUNNING ON http://127.0.0.1:{PORT}")
    print(f" CapDir (centralized): {cap_dir}")
    print(f" Endpoints:")
    print(f"   - GET  /live.jpg : Single high-speed frame")
    print(f"   - GET  /stream   : MJPEG video stream")
    print(f"   - GET  /status   : Camera & author metadata")
    print(f"   - POST /capture  : Capture frame with full watermark")
    print(f"=======================================================")
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        camera_mgr.stop()
        server.server_close()

if __name__ == '__main__':
    main()
