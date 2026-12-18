import js from '@eslint/js'
import globals from 'globals'
import reactHooks from 'eslint-plugin-react-hooks'
import reactRefresh from 'eslint-plugin-react-refresh'
import tseslint from 'typescript-eslint'
import { defineConfig, globalIgnores } from 'eslint/config'

export default defineConfig([
  // coss ui 是通过 shadcn registry 原样 vendored 的上游源码；新版 react-hooks
  // 规则与它的写法不兼容。这里只 lint 云熙自己写的 App / bridge / entry。
  globalIgnores([
    'dist',
    'src/components/chat',
    'src/components/ui',
    'src/components/theme-provider.tsx',
    'src/hooks',
    'src/lib/composer-*',
    'src/lib/utils.ts',
  ]),
  {
    files: ['**/*.{ts,tsx}'],
    extends: [
      js.configs.recommended,
      tseslint.configs.recommended,
      reactHooks.configs.flat.recommended,
      reactRefresh.configs.vite,
    ],
    languageOptions: {
      globals: globals.browser,
    },
    rules: {
      'react-refresh/only-export-components': 'off',
    },
  },
])
