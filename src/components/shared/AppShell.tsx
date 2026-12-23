"use client";

import { useState } from "react";
import { usePathname, useRouter } from "next/navigation";
import { Sidebar } from "./Sidebar";
import { Header } from "./Header";
import { MobileTopBar } from "./mobile/MobileTopBar";
import { MobileTabBar } from "./mobile/MobileTabBar";
import { NotificationToaster } from "./NotificationToaster";
import { PushRegistrar } from "./PushRegistrar";
import { UserRoleProvider } from "./UserRoleContext";
import { WhatsNewBanner } from "./WhatsNewBanner";
import { DesktopBridge } from "./DesktopBridge";
import { MenuActions } from "./MenuActions";
import { FeatureTips } from "./FeatureTips";
import { LaunchShow } from "./launch/LaunchShow";
import { SpaceBackground } from "./launch/SpaceBackground";
import launchStyles from "./launch/launch.module.css";
import type { UserRole } from "@/lib/permissions/types";
import { useBeforeLaunch } from "@/lib/stores/launch";
import { cn } from "@/lib/utils";

function ImpersonationBanner({ userName, userRole }: { userName: string; userRole: string }) {
  const router = useRouter();
  const [loading, setLoading] = useState(false);

  async function stopImpersonation() {
    setLoading(true);
    await fetch("/api/admin/stop-impersonate", { method: "POST" });
    router.push("/utenti");
    router.refresh();
  }

  return (
    <div className="bg-orange-500 text-white px-4 py-2 flex items-center justify-between gap-4 shrink-0">
      <span className="text-sm font-medium">
        👁 Stai visualizzando l&apos;app come <strong>{userName}</strong> ({userRole})
      </span>
      <button
        onClick={stopImpersonation}
        disabled={loading}
        className="text-sm bg-background text-orange-600 font-semibold px-3 py-1 rounded-md hover:bg-muted shrink-0"
      >
        {loading ? "..." : "Torna al tuo account"}
      </button>
    </div>
  );
}

interface AppShellProps {
  children: React.ReactNode;
  userRole: string;
  userName: string;
  userEmail: string;
  trashCount?: number;
  isImpersonated?: boolean;
}

export function AppShell({ children, userRole, userName, userEmail, trashCount = 0, isImpersonated = false }: AppShellProps) {
  const pathname = usePathname();
  // Le pagine "immersive" (editor preventivo) gestiscono la propria chrome mobile:
  // nascondiamo top bar + tab bar e azzeriamo il padding mobile.
  const immersive = pathname.startsWith("/preventivi/");
  // Fino all'uscita di Dieffe 5 la Dashboard ha lo sfondo dell'annuncio (DF-032):
  // sempre scura, anche con il tema chiaro. All'uscita torna com'era, da sola.
  const isSpace = useBeforeLaunch() && pathname === "/dashboard";

  return (
    <UserRoleProvider role={userRole as UserRole}>
      {/* Montati una sola volta: toast in-app + registrazione service worker push */}
      <NotificationToaster />
      <PushRegistrar />
      <DesktopBridge />
      <MenuActions />
      <FeatureTips user={userEmail} />
      {/* Annuncio di Dieffe 5 e passaggio alla nuova app Mac (DF-032) */}
      <LaunchShow />
      <div className="lg:flex lg:h-screen lg:overflow-hidden">
        {/* Sidebar desktop — invariata */}
        <div className="hidden lg:block">
          <Sidebar userRole={userRole} trashCount={trashCount} />
        </div>

        {/* Top bar mobile (fissa, frosted) */}
        {!immersive && (
          <div className={isSpace ? cn("dark", launchStyles.space) : undefined}>
            <MobileTopBar userName={userName} />
          </div>
        )}

        {/* Colonna contenuto */}
        <div
          className={cn(
            "lg:flex lg:flex-1 lg:flex-col lg:overflow-hidden lg:min-w-0",
            // App Mac: pannello arrotondato staccato dalla finestra (globals.css)
            "desktop-panel",
            !immersive && "pt-topbar lg:pt-0",
            isSpace && cn("dark", launchStyles.space, launchStyles.spacePanel)
          )}
        >
          {isSpace && <SpaceBackground />}
          {/* Header desktop — invariato (l'hamburger interno è lg:hidden, mai visibile qui) */}
          <div className="hidden lg:block">
            <Header userName={userName} userEmail={userEmail} />
          </div>

          {isImpersonated && <ImpersonationBanner userName={userName} userRole={userRole} />}

          {/* Novità della versione corrente (chiudibile, una volta per versione) */}
          <WhatsNewBanner />

          <main
            className={cn(
              // relative: gli input nascosti posizionati in assoluto (Radix
              // Switch/Select dentro i form) restano dentro il contenitore che
              // scorre, invece di allungare il documento e far "scappare" la pagina.
              "relative bg-background lg:flex-1 lg:overflow-y-auto mac:bg-transparent",
              !immersive && "pb-tabbar lg:pb-0"
            )}
          >
            {children}
          </main>
        </div>

        {/* Tab bar mobile (fissa, frosted) */}
        {!immersive && (
          <div className={isSpace ? cn("dark", launchStyles.space) : undefined}>
            <MobileTabBar />
          </div>
        )}
      </div>
    </UserRoleProvider>
  );
}
