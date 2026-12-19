import { Route, Routes } from 'react-router';

import MainLayout from '../components/layout/MainLayout';
import ClosetPage from '../pages/ClosetPage';
import ClothingCreatePage from '../pages/ClothingCreatePage';
import RecommendationPage from '../pages/RecommendationPage';
import NotFoundPage from '../pages/NotFoundPage';

function AppRouter() {
  return (
    <Routes>
      <Route element={<MainLayout />}>
        <Route index element={<ClosetPage />} />

        <Route path="clothing/new" element={<ClothingCreatePage />} />

        <Route path="recommendation" element={<RecommendationPage />} />

        <Route path="*" element={<NotFoundPage />} />
      </Route>
    </Routes>
  );
}

export default AppRouter;
