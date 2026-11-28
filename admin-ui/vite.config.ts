import {fileURLToPath} from 'node:url';
import {defineConfig} from 'vite';
import react from '@vitejs/plugin-react';

const expoPreview = process.env.SQUID_EXPO_FLOW_PREVIEW === '1';
const expoPath = (path: string) => fileURLToPath(new URL('../admin-expo/' + path, import.meta.url));

export default defineConfig({
  plugins: [react()],
  base: '/admin-app/',
  define: {'import.meta.env.VITE_EXPO_FLOW_PREVIEW': JSON.stringify(expoPreview)},
  resolve: expoPreview ? {
    dedupe: ['react', 'react-dom'],
    extensions: ['.web.mjs', '.web.js', '.web.ts', '.web.jsx', '.web.tsx', '.mjs', '.js', '.mts', '.ts', '.jsx', '.tsx', '.json'],
    alias: [
      {find: 'virtual:expo-overview', replacement: expoPath('src/App.tsx')},
      {find: /^react-native$/, replacement: expoPath('node_modules/react-native-web/dist/index.js')},
    ],
  } : undefined,
  build: {outDir: 'dist', emptyOutDir: true},
  server: {host: '127.0.0.1', proxy: {'/admin/v1': 'http://127.0.0.1:3000'}},
});
