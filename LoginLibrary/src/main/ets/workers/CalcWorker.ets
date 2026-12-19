import { ErrorEvent, MessageEvents, ThreadWorkerGlobalScope, worker } from '@kit.ArkTS';
import { WorkerRequest, WorkerResponse, WorkerTaskType } from './WorkerMessages';

const workerPort: ThreadWorkerGlobalScope = worker.workerPort;

workerPort.onmessage = (event: MessageEvents): void => {
  const started = Date.now();
  try {
    const request = event.data as WorkerRequest;
    const result = runTask(request.type, request.value);
    const response: WorkerResponse = {
      requestId: request.requestId,
      type: request.type,
      ok: true,
      result: result,
      costMs: Date.now() - started,
      message: '计算完成'
    };
    workerPort.postMessage(response);
  } catch (err) {
    const fail: WorkerResponse = {
      requestId: 0,
      type: 'echo',
      ok: false,
      result: '',
      costMs: Date.now() - started,
      message: `Worker 处理失败: ${JSON.stringify(err)}`
    };
    try {
      const request = event.data as WorkerRequest;
      fail.requestId = request.requestId;
      fail.type = request.type;
    } catch (_ignore) {
    }
    workerPort.postMessage(fail);
  }
};

workerPort.onmessageerror = (event: MessageEvents): void => {
  const response: WorkerResponse = {
    requestId: -1,
    type: 'echo',
    ok: false,
    result: '',
    costMs: 0,
    message: `消息反序列化失败: ${JSON.stringify(event.data)}`
  };
  workerPort.postMessage(response);
};

workerPort.onerror = (err: ErrorEvent): void => {
  console.error(`CalcWorker onerror: ${err.message}`);
};

function runTask(type: WorkerTaskType, value: string | number): string | number {
  switch (type) {
    case 'echo':
      return `Worker 收到: ${value}`;
    case 'sum':
      return sumTo(asPositiveInt(value, 1));
    case 'fib':
      return fibonacci(asPositiveInt(value, 0));
    case 'primeCount':
      return countPrimes(asPositiveInt(value, 2));
    default:
      return `未知任务: ${type}`;
  }
}

function asPositiveInt(value: string | number, fallback: number): number {
  const n = typeof value === 'number' ? value : Number.parseInt(value, 10);
  if (Number.isNaN(n) || n < 0) {
    return fallback;
  }
  return Math.floor(n);
}

/** 1..n 累加，用于模拟耗时计算 */
function sumTo(n: number): number {
  let total = 0;
  for (let i = 1; i <= n; i++) {
    total += i;
  }
  return total;
}

/** 迭代求第 n 项斐波那契（n 不宜过大） */
function fibonacci(n: number): number {
  if (n <= 1) {
    return n;
  }
  let a = 0;
  let b = 1;
  for (let i = 2; i <= n; i++) {
    const next = a + b;
    a = b;
    b = next;
  }
  return b;
}

/** 统计 [2, n] 内质数个数 */
function countPrimes(n: number): number {
  if (n < 2) {
    return 0;
  }
  let count = 0;
  for (let i = 2; i <= n; i++) {
    if (isPrime(i)) {
      count++;
    }
  }
  return count;
}

function isPrime(num: number): boolean {
  if (num < 2) {
    return false;
  }
  if (num === 2) {
    return true;
  }
  if (num % 2 === 0) {
    return false;
  }
  const limit = Math.floor(Math.sqrt(num));
  for (let i = 3; i <= limit; i += 2) {
    if (num % i === 0) {
      return false;
    }
  }
  return true;
}
