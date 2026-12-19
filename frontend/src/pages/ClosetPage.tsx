import { Link } from 'react-router';

function ClosetPage() {
  const categories = ['아우터', '상의', '하의', '신발'];

  return (
    <>
      <h1 className="text-3xl font-bold tracking-tight">내 옷장</h1>

      <p className="mt-2 text-secondary">나만의 옷장을 관리하고 새로운 코디를 발견해 보세요.</p>

      <div className="mt-8 grid grid-cols-2 gap-4 md:grid-cols-4">
        {categories.map((category) => (
          <div key={category} className="rounded-card border border-border bg-surface p-6">
            <p className="text-sm text-secondary">{category}</p>
            <p className="mt-3 text-3xl font-semibold">0</p>
          </div>
        ))}
      </div>

      <div className="mt-8 rounded-card border border-border bg-surface px-6 py-20 text-center">
        <h2 className="text-xl font-semibold">아직 등록된 의류가 없어요.</h2>

        <p className="mt-2 text-sm text-secondary">첫 번째 옷을 등록해 보세요.</p>

        <Link
          to="/clothing/new"
          className="mt-6 inline-block rounded-button bg-primary px-6 py-3 text-sm font-medium text-white transition-colors hover:bg-accent"
        >
          + 의류 등록
        </Link>
      </div>
    </>
  );
}

export default ClosetPage;
