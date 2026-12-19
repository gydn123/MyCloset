import { Link } from 'react-router';

function NotFoundPage() {
  return (
    <div className="py-24 text-center">
      <h1 className="text-6xl font-bold">404</h1>

      <p className="mt-4 text-secondary">요청하신 페이지를 찾을 수 없습니다.</p>

      <Link to="/" className="mt-6 inline-block rounded-button bg-primary px-6 py-3 text-white">
        홈으로 돌아가기
      </Link>
    </div>
  );
}

export default NotFoundPage;
