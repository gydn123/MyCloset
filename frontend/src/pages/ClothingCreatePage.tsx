import { Link } from 'react-router';

function ClothingCreatePage() {
  return (
    <>
      <h1 className="text-3xl font-bold tracking-tight">의류 등록</h1>

      <p className="mt-2 text-secondary">보유하고 있는 의류 정보를 등록해 주세요.</p>

      <div className="mt-8 rounded-card border border-border bg-surface p-8">
        <p>의류 등록 폼 구현 예정</p>
      </div>

      <Link to="/" className="mt-6 inline-block text-sm text-secondary hover:text-primary">
        ← 내 옷장으로 돌아가기
      </Link>
    </>
  );
}

export default ClothingCreatePage;
