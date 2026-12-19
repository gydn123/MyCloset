import { Outlet } from 'react-router';

import Header from './Header';

function MainLayout() {
  return (
    <div className="min-h-screen bg-background">
      <Header />

      <main className="mx-auto max-w-6xl px-6 py-12">
        <Outlet />
      </main>
    </div>
  );
}

export default MainLayout;
