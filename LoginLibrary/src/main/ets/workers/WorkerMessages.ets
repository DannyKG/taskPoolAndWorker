/** Host <-> Worker 可序列化消息约定 */

export type WorkerTaskType = 'echo' | 'sum' | 'fib' | 'primeCount';

export interface WorkerRequest {
  requestId: number;
  type: WorkerTaskType;
  /** echo: 字符串；其余任务: 计算规模 n */
  value: string | number;
}

export interface WorkerResponse {
  requestId: number;
  type: WorkerTaskType;
  ok: boolean;
  result: string | number;
  costMs: number;
  message: string;
}
