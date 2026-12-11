import { isSupabaseConfigured } from "./lib/supabase";

function App() {
  return (
    <main className="page-shell">
      <nav className="topbar" aria-label="Main navigation">
        <a className="brand" href="/" aria-label="Viyan home">
          <span className="brand-mark">V</span>
          <span>viyan<span className="brand-plus">+</span></span>
        </a>
        <span className="topbar-note">Opportunity intelligence</span>
      </nav>

      <section className="hero">
        <div className="eyebrow">
          <span className="status-dot" />
          A clearer way to find what matters
        </div>
        <h1>
          Discover more.
          <br />
          <span>Miss nothing.</span>
        </h1>
        <p className="hero-copy">
          One place to discover schemes, services, benefits and opportunities
          that are relevant to your life — with clarity about what is verified
          and what still needs confirmation.
        </p>
        <div className="hero-actions">
          <button className="primary-button" type="button" disabled>
            Explore opportunities <span aria-hidden="true">↗</span>
          </button>
          <span className="launch-note">The platform is being built.</span>
        </div>
      </section>

      <section className="foundation-panel" aria-label="Project foundation status">
        <div>
          <p className="panel-kicker">FOUNDATION STATUS</p>
          <h2>Building the reliable layer first.</h2>
          <p className="panel-copy">
            Viyan is being prepared with a secure database foundation before
            live opportunity data is introduced.
          </p>
        </div>
        <div className="connection-status">
          <span className={isSupabaseConfigured ? "status-dot" : "status-dot status-dot-muted"} />
          <div>
            <strong>Database configuration</strong>
            <span>{isSupabaseConfigured ? "Environment values detected" : "Awaiting local environment setup"}</span>
          </div>
        </div>
      </section>

      <footer className="footer">
        <span>© {new Date().getFullYear()} Viyan</span>
        <span>Discover More. Miss Nothing.</span>
      </footer>
    </main>
  );
}

export default App;
