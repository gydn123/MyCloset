import js from '@eslint/js';
import globals from 'globals';
import reactHooks from 'eslint-plugin-react-hooks';
import reactRefresh from 'eslint-plugin-react-refresh';
import tseslint from 'typescript-eslint';
import { defineConfig, globalIgnores } from 'eslint/config';
import eslintConfigPrettier from 'eslint-config-prettier/flat';

export default defineConfig([
  globalIgnores(['dist', 'coverage']),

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
      // 사용하지 않는 변수 경고
      '@typescript-eslint/no-unused-vars': [
        'warn',
        {
          argsIgnorePattern: '^_',
          varsIgnorePattern: '^_',
        },
      ],

      // 명시적인 any 타입 사용 금지
      '@typescript-eslint/no-explicit-any': 'error',

      // 타입 import 구분
      '@typescript-eslint/consistent-type-imports': 'warn',

      // console.log 사용 경고
      'no-console': ['warn', { allow: ['warn', 'error'] }],

      // debugger 사용 금지
      'no-debugger': 'error',

      // 엄격한 동등 비교 사용
      eqeqeq: ['error', 'always'],

      // 재할당하지 않는 변수는 const 사용
      'prefer-const': 'error',
    },
  },

  // Prettier와 충돌하는 ESLint 규칙 비활성화
  eslintConfigPrettier,
]);
