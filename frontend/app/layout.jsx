export const metadata = {
  title: 'Collector.shop',
  description: 'Achat et vente d\'objets de collection entre particuliers',
};

export default function RootLayout({ children }) {
  return (
    <html lang="fr">
      <body style={{ fontFamily: 'system-ui, sans-serif', maxWidth: 720, margin: '2rem auto' }}>
        {children}
      </body>
    </html>
  );
}
