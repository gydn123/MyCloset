function App() {
  return (
    <main className="min-h-screen bg-background">
      <header className="border-b border-border bg-surface">
        <div className="mx-auto flex max-w-6xl items-center justify-between px-6 py-5">
          <h1 className="text-2xl font-bold tracking-tight">MyCloset</h1>

          <nav className="flex gap-6 text-sm text-secondary">
            <span className="font-semibold text-primary">내 옷장</span>
            <span>코디 추천</span>
          </nav>
        </div>
      </header>

      <section className="mx-auto max-w-6xl px-6 py-12">
        <h2 className="text-3xl font-bold tracking-tight">내 옷장</h2>

        <p className="mt-2 text-secondary">나만의 옷장을 관리하고 새로운 코디를 발견해 보세요.</p>

        <div className="mt-8 grid grid-cols-2 gap-4 md:grid-cols-4">
          {['아우터', '상의', '하의', '신발'].map((category) => (
            <div key={category} className="rounded-card border border-border bg-surface p-6">
              <p className="text-sm text-secondary">{category}</p>
              <p className="mt-3 text-3xl font-semibold">0</p>
            </div>
          ))}
        </div>

        <div className="mt-8 rounded-card border border-border bg-surface px-6 py-20 text-center">
          <h3 className="text-xl font-semibold">아직 등록된 의류가 없어요.</h3>

          <p className="mt-2 text-sm text-secondary">첫 번째 옷을 등록해 보세요.</p>

          <button
            type="button"
            className="mt-6 rounded-button bg-primary px-6 py-3 text-sm font-medium text-white transition-colors hover:bg-accent"
          >
            + 의류 등록
          </button>
        </div>
      </section>
    </main>
  );
}

export default App;
