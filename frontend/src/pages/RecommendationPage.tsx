function RecommendationPage() {
  return (
    <>
      <h1 className="text-3xl font-bold tracking-tight">코디 추천</h1>

      <p className="mt-2 text-secondary">
        오늘의 날씨와 선호하는 스타일을 바탕으로 코디를 추천해 드려요.
      </p>

      <div className="mt-8 rounded-card border border-border bg-surface px-6 py-20 text-center">
        <h2 className="text-xl font-semibold">추천할 의류가 부족해요.</h2>

        <p className="mt-2 text-secondary">옷장에 의류를 등록하면 코디를 추천받을 수 있어요.</p>
      </div>
    </>
  );
}

export default RecommendationPage;
