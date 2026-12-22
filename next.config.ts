import type { NextConfig } from "next";

const nextConfig: NextConfig = {
  reactCompiler: true,
  experimental: {
    serverActions: { bodySizeLimit: "10mb" },
  },
  images: {
    remotePatterns: [
      { protocol: "https", hostname: "res.cloudinary.com" },
    ],
  },
  // Il listino non c'è più (I-004): segnalibri, notifiche vecchie e menu dell'app desktop.
  async redirects() {
    return [{ source: "/listino", destination: "/preventivi", permanent: false }];
  },
  serverExternalPackages: [
    "argon2",
    "pino",
    "@react-pdf/renderer",
    "exceljs",
    "cloudinary",
  ],
};

export default nextConfig;
