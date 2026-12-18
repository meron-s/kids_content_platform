#!/usr/bin/env node

/**
 * Universal project process stopper for Ethio Kids Platform.
 * Stops Backend (port 4000), Admin (port 3000), Prisma Studio (port 5555),
 * and optionally Docker containers.
 */

const { execSync } = require("child_process");

const PORTS = [
  { port: 4000, name: "Backend API (Express)" },
  { port: 3000, name: "Admin Dashboard (Next.js)" },
  { port: 5555, name: "Prisma Studio" },
];

function getPidsOnPort(port) {
  try {
    const isWin = process.platform === "win32";
    if (isWin) {
      const output = execSync(`netstat -ano | findstr :${port}`).toString();
      const lines = output.trim().split("\n");
      const pids = new Set();
      for (const line of lines) {
        const parts = line.trim().split(/\s+/);
        const pid = parts[parts.length - 1];
        if (pid && !isNaN(pid) && pid !== "0") pids.add(pid);
      }
      return Array.from(pids);
    } else {
      const output = execSync(`lsof -ti :${port} 2>/dev/null`).toString();
      return output
        .trim()
        .split("\n")
        .map((p) => p.trim())
        .filter((p) => p.length > 0 && !isNaN(p));
    }
  } catch {
    return [];
  }
}

function killPid(pid) {
  try {
    const isWin = process.platform === "win32";
    if (isWin) {
      execSync(`taskkill /F /PID ${pid} 2>nul`);
    } else {
      execSync(`kill -9 ${pid} 2>/dev/null`);
    }
    return true;
  } catch {
    return false;
  }
}

function stopPorts() {
  console.log("\n🛑 Stopping running servers and freeing ports...");
  let stoppedCount = 0;

  for (const { port, name } of PORTS) {
    const pids = getPidsOnPort(port);
    if (pids.length > 0) {
      for (const pid of pids) {
        const killed = killPid(pid);
        if (killed) {
          console.log(`  ✓ Stopped ${name} on port ${port} (PID ${pid})`);
          stoppedCount++;
        }
      }
    } else {
      console.log(`  • Port ${port} (${name}) is already free`);
    }
  }

  // Also stop running flutter run processes if any
  try {
    if (process.platform !== "win32") {
      const flutterPids = execSync("pgrep -f 'flutter_tools.snapshot|flutter run' 2>/dev/null")
        .toString()
        .trim()
        .split("\n")
        .filter(Boolean);
      for (const fpid of flutterPids) {
        if (killPid(fpid)) {
          console.log(`  ✓ Stopped Flutter runner (PID ${fpid})`);
          stoppedCount++;
        }
      }
    }
  } catch {}

  return stoppedCount;
}

function stopDocker() {
  console.log("\n🐳 Stopping Docker containers (Postgres & MinIO)...");
  try {
    execSync("docker compose -f backend/docker-compose.yml down", { stdio: "inherit" });
    console.log("  ✓ Docker containers stopped successfully");
  } catch (err) {
    console.log("  • Docker is either not running or containers were already stopped.");
  }
}

function main() {
  const args = process.argv.slice(2);
  const stopDockerToo = args.includes("--docker") || args.includes("-d") || args.includes("--all");

  const stopped = stopPorts();

  if (stopDockerToo) {
    stopDocker();
  } else {
    console.log("\n💡 Tip: Run 'npm run stop:all' to also shut down Docker Postgres & MinIO containers.");
  }

  console.log(`\n✨ All project processes stopped (${stopped} process(es) terminated).\n`);
}

main();
