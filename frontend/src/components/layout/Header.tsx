import { Link, NavLink } from 'react-router';

function Header() {
  return (
    <header className="border-b border-border bg-surface">
      <div className="mx-auto flex max-w-6xl items-center justify-between px-6 py-5">
        <Link to="/" className="text-2xl font-bold tracking-tight">
          MyCloset
        </Link>

        <nav className="flex gap-6 text-sm" aria-label="주요 메뉴">
          <NavLink
            to="/"
            end
            className={({ isActive }) =>
              isActive ? 'font-semibold text-primary' : 'text-secondary hover:text-primary'
            }
          >
            내 옷장
          </NavLink>

          <NavLink
            to="/recommendation"
            className={({ isActive }) =>
              isActive ? 'font-semibold text-primary' : 'text-secondary hover:text-primary'
            }
          >
            코디 추천
          </NavLink>
        </nav>
      </div>
    </header>
  );
}

export default Header;
