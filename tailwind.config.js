/** @type {import('tailwindcss').Config} */
export default {
  content: ["./index.html", "./bintang-peradaban/index.html"],
  theme: {
    extend: {
      colors: {
        abyss: '#040914',
        navy: { deep: '#060D1E', royal: '#0A162D', surface: '#101F3D', line: '#1A2E56' },
        gold: { metal: '#C5A059', bright: '#E2C275', antique: '#9A7A38' },
        warm: { white: '#FAF8F5', parch: '#F3EFEA', stone: '#E8E2D8' },
        agro: { deep: '#1E3F20', leaf: '#2D5A27' }
      },
      fontFamily: {
        serifdisplay: ['"Cormorant Garamond"', 'Georgia', 'serif'],
        arabic: ['"Amiri"', 'serif'],
        monoaccent: ['"JetBrains Mono"', 'monospace'],
        jakarta: ['"Plus Jakarta Sans"', 'system-ui', 'sans-serif']
      },
      boxShadow: {
        soft: '0 4px 24px rgba(10,22,45,0.06)',
        lift: '0 18px 48px -12px rgba(10,22,45,0.18)',
        goldglow: '0 4px 28px rgba(197,160,89,0.30)',
        deep: '0 8px 32px rgba(4,9,20,0.45)'
      }
    }
  },
  plugins: []
};
