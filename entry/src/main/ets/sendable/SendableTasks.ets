/**
 * TaskPool 并发任务。
 * @Concurrent 函数只能使用参数和自己 import 的模块，不能捕获外层变量或组件 this。
 */
import { collections } from '@kit.ArkTS';
import { OrderLine, OrderSummary, Product } from './SendableModels';

@Concurrent
export function sumAmount(lines: collections.Array<OrderLine>): number {
  let total: number = 0;
  lines.forEach((line: OrderLine) => {
    total += line.amount;
  });
  return total;
}

@Concurrent
export function buildSummary(lines: collections.Array<OrderLine>): OrderSummary {
  let total: number = 0;
  const tags: collections.Array<string> = new collections.Array<string>();
  lines.forEach((line: OrderLine) => {
    total += line.amount;
    tags.push(line.id);
  });
  return new OrderSummary(lines.length, total, tags);
}

@Concurrent
export function discountPrices(
  products: collections.Array<Product>,
  rate: number
): collections.Array<Product> {
  const next: collections.Array<Product> = new collections.Array<Product>();
  products.forEach((item: Product) => {
    next.push(new Product(item.sku, item.price * rate));
  });
  return next;
}

@Concurrent
export function mergeSkuMap(
  left: collections.Map<string, number>,
  right: collections.Map<string, number>
): collections.Map<string, number> {
  const result: collections.Map<string, number> = new collections.Map<string, number>();
  left.forEach((value: number, key: string) => {
    result.set(key, value);
  });
  right.forEach((value: number, key: string) => {
    const oldValue: number = result.has(key) ? (result.get(key) as number) : 0;
    result.set(key, oldValue + value);
  });
  return result;
}
