/**
 * @Sendable + TaskPool 单元测试（Hypium）
 *
 * 放入 DevEco 工程：
 * 1. 把本目录三个文件拷到 entry/src/test/Sendable/（或任意 test 目录）
 * 2. 在 List.test.ets 里注册：SendableTest()
 * 3. 运行 OhosTest / 本地单元测试
 */
import { collections, taskpool } from '@kit.ArkTS';
import { describe, it, expect } from '@ohos/hypium';
import { OrderLine, OrderSummary, Product } from './SendableModels';
import {
  buildSummary,
  discountPrices,
  mergeSkuMap,
  sumAmount
} from './SendableTasks';

export async function sendBuildSummary() {
  let aray: collections.Array<OrderLine> = new collections.Array<OrderLine>();
  for (let index = 0; index < 10; index++) {
    const item = new OrderLine(index + '', 100 +index)
    aray.push(item)
  }
  const result = await taskpool.execute(buildSummary, aray) as OrderSummary
}

export default function SendableTest() {
  describe('Sendable_TaskPool', () => {
    it('pass_Sendables_Array_and_sum_in_TaskPool', 0, async (done: Function) => {
      const lines: collections.Array<OrderLine> = new collections.Array<OrderLine>();
      lines.push(new OrderLine('A100', 12.5));
      lines.push(new OrderLine('A101', 7.5));
      lines.push(new OrderLine('A102', 10));

      const total: number = await taskpool.execute(sumAmount, lines) as number;
      expect(total).assertEqual(30);
      done();
    });

    it('return_Sendable_object_from_TaskPool', 0, async (done: Function) => {
      const lines: collections.Array<OrderLine> = new collections.Array<OrderLine>();
      lines.push(new OrderLine('vip', 100));
      lines.push(new OrderLine('normal', 40));

      const summary: OrderSummary =
        await taskpool.execute(buildSummary, lines) as OrderSummary;
      expect(summary.count).assertEqual(2);
      expect(summary.total).assertEqual(140);
      expect(summary.tags.length).assertEqual(2);
      expect(summary.tags[0]).assertEqual('vip');
      done();
    });

    it('transform_Sendable_array_with_rate', 0, async (done: Function) => {
      const products: collections.Array<Product> = new collections.Array<Product>();
      products.push(new Product('sku-1', 200));
      products.push(new Product('sku-2', 50));

      const discounted =
        await taskpool.execute(discountPrices, products, 0.8) as collections.Array<Product>;
      expect(discounted.length).assertEqual(2);
      expect(discounted[0].price).assertEqual(160);
      expect(discounted[1].price).assertEqual(40);
      expect(discounted[0].sku).assertEqual('sku-1');
      done();
    });

    it('merge_collections_Map_in_TaskPool', 0, async (done: Function) => {
      const left: collections.Map<string, number> = new collections.Map<string, number>();
      left.set('apple', 2);
      left.set('banana', 1);

      const right: collections.Map<string, number> = new collections.Map<string, number>();
      right.set('apple', 3);
      right.set('orange', 4);

      const merged =
        await taskpool.execute(mergeSkuMap, left, right) as collections.Map<string, number>;
      expect(merged.get('apple')).assertEqual(5);
      expect(merged.get('banana')).assertEqual(1);
      expect(merged.get('orange')).assertEqual(4);
      expect(merged.size).assertEqual(3);
      done();
    });

    it('empty_array_returns_zero', 0, async (done: Function) => {
      const empty: collections.Array<OrderLine> = new collections.Array<OrderLine>();
      const total: number = await taskpool.execute(sumAmount, empty) as number;
      expect(total).assertEqual(0);
      done();
    });
  });
}
