import { useState, useEffect } from 'react';
import { X, Download, Smartphone } from 'lucide-react';

const APK_URL =
  'https://github.com/MHAchrain/PROYEK-2-RERE-PetShop/releases/download/v1.0.0/rere-petshop.apk';

export default function DownloadAppPopup() {
  const [open, setOpen] = useState(false);

  useEffect(() => {
    const dismissed = sessionStorage.getItem('rere_app_popup_closed');
    if (!dismissed) {
      const timer = setTimeout(() => setOpen(true), 1200);
      return () => clearTimeout(timer);
    }
  }, []);

  const handleClose = () => {
    sessionStorage.setItem('rere_app_popup_closed', '1');
    setOpen(false);
  };

  if (!open) return null;

  return (
    <div
      className="fixed inset-0 z-50 flex items-center justify-center bg-black/50 p-4 backdrop-blur-[1px]"
      role="dialog"
      aria-modal="true"
      aria-labelledby="download-app-title"
    >
      <div className="relative w-full max-w-sm rounded-2xl bg-white p-6 shadow-2xl border border-gray-100">
        <button
          type="button"
          onClick={handleClose}
          aria-label="Tutup popup download aplikasi"
          className="absolute right-3 top-3 rounded-full p-1.5 text-gray-400 hover:bg-gray-100 hover:text-gray-700 transition"
        >
          <X className="h-4 w-4" />
        </button>

        <div className="flex flex-col items-center text-center">
          <div className="mb-3 flex h-12 w-12 items-center justify-center rounded-2xl bg-[#981b1e]/10 text-[#981b1e]">
            <Smartphone className="h-6 w-6" />
          </div>

          <h3
            id="download-app-title"
            className="text-lg font-bold text-gray-900"
          >
            Download Aplikasi ReRe Petshop
          </h3>
          <p className="mt-1.5 text-xs leading-relaxed text-gray-600">
            Belanja kebutuhan anabul, booking grooming, dan cek invoice lebih praktis langsung dari aplikasi Android resmi kami.
          </p>

          <div className="mt-5 flex w-full flex-col gap-2">
            <a
              href={APK_URL}
              target="_blank"
              rel="noopener noreferrer"
              onClick={handleClose}
              className="inline-flex w-full items-center justify-center gap-2 rounded-full bg-[#981b1e] px-5 py-2.5 text-sm font-semibold text-white hover:bg-[#7d1518] transition"
            >
              <Download className="h-4 w-4" />
              <span>Download APK</span>
            </a>
            <button
              type="button"
              onClick={handleClose}
              className="w-full rounded-full px-4 py-2 text-xs font-medium text-gray-500 hover:bg-gray-100 transition"
            >
              Nanti Saja
            </button>
          </div>
        </div>
      </div>
    </div>
  );
}
