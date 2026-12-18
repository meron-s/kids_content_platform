#!/usr/bin/env node
const { execSync, spawn } = require('child_process');
const path = require('path');
const net = require('net');

const backendDir = path.resolve(__dirname, '..');
const composeFile = path.join(backendDir, 'docker-compose.yml');

function log(emoji, msg) {
  console.log(`\x1b[36m${emoji} [EthioKids Dev]\x1b[0m ${msg}`);
}

function logSuccess(msg) {
  console.log(`\x1b[32m✔\x1b[0m ${msg}`);
}

function logWarn(msg) {
  console.log(`\x1b[33m⚠️\x1b[0m ${msg}`);
}

function isDockerRunning() {
  try {
    execSync('docker info', { stdio: 'ignore' });
    return true;
  } catch {
    return false;
  }
}

async function waitForDocker(timeoutSec = 30) {
  if (isDockerRunning()) return true;

  log('🐳', 'Docker daemon is not running. Attempting to start Docker Desktop...');
  if (process.platform === 'darwin') {
    try {
      execSync('open -a Docker', { stdio: 'ignore' });
    } catch {
      logWarn('Could not automatically launch Docker.app.');
    }
  }

  const startTime = Date.now();
  while (Date.now() - startTime < timeoutSec * 1000) {
    if (isDockerRunning()) {
      logSuccess('Docker daemon is now responsive.');
      return true;
    }
    await new Promise((r) => setTimeout(r, 2000));
  }

  throw new Error(
    'Docker daemon did not become ready within 30 seconds. Please make sure Docker Desktop is running.'
  );
}

async function checkPortOpen(port, host = '127.0.0.1', timeoutMs = 15000) {
  const start = Date.now();
  while (Date.now() - start < timeoutMs) {
    const isOpen = await new Promise((resolve) => {
      const socket = new net.Socket();
      socket.setTimeout(1000);
      socket.once('connect', () => {
        socket.destroy();
        resolve(true);
      });
      socket.once('error', () => {
        socket.destroy();
        resolve(false);
      });
      socket.once('timeout', () => {
        socket.destroy();
        resolve(false);
      });
      socket.connect(port, host);
    });

    if (isOpen) return true;
    await new Promise((r) => setTimeout(r, 1000));
  }
  return false;
}

async function main() {
  try {
    // 1. Docker Daemon Check
    await waitForDocker();

    // 2. Start Compose Services
    log('📦', 'Ensuring Docker containers (PostgreSQL & MinIO S3) are running...');
    execSync(`docker compose -f "${composeFile}" up -d`, { stdio: 'inherit' });
    logSuccess('Containers are running (Postgres on 5432, MinIO on 9000/9001).');

    // 3. Wait for Postgres port to be open
    log('⏳', 'Waiting for PostgreSQL to accept connections on port 5432...');
    const pgReady = await checkPortOpen(5432);
    if (!pgReady) {
      logWarn('Postgres port 5432 did not respond in time, attempting Prisma sync anyway...');
    }

    // 4. Prisma Sync
    log('🗄️', 'Synchronizing Prisma schema with database...');
    execSync('npx prisma db push', { cwd: backendDir, stdio: 'inherit' });
    logSuccess('Database schema is in sync.');

    // 4.1 USB Port Forwarding for Connected Android Devices
    try {
      execSync('adb reverse tcp:4000 tcp:4000 && adb reverse tcp:9000 tcp:9000', { stdio: 'ignore' });
      logSuccess('ADB reverse port forwarding active for USB Android device (ports 4000, 9000).');
    } catch {
      // Non-blocking if no adb or USB device attached
    }

    // 5. Start TSX Dev Server
    log('🚀', 'Launching backend development server (tsx watch)...');
    console.log('----------------------------------------------------');
    const devServer = spawn('npx', ['tsx', 'watch', 'src/server.ts'], {
      cwd: backendDir,
      stdio: 'inherit',
      env: process.env,
    });

    devServer.on('close', (code) => {
      process.exit(code || 0);
    });

    const forwardSignal = (sig) => {
      process.on(sig, () => {
        if (!devServer.killed) {
          devServer.kill(sig);
        }
      });
    };
    forwardSignal('SIGINT');
    forwardSignal('SIGTERM');
  } catch (err) {
    console.error('\x1b[31m[EthioKids Dev Error]\x1b[0m', err.message || err);
    process.exit(1);
  }
}

main();
