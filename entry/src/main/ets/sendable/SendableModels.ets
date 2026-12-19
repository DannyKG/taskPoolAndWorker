/**
 * Sendable 数据模型。
 * 规则：字段只能是 number / string / boolean / Sendable / collections 集合。
 */
import { collections } from '@kit.ArkTS';

@Sendable
export class OrderLine {
  id: string = '';
  amount: number = 0;

  constructor(id: string, amount: number) {
    this.id = id;
    this.amount = amount;
  }
}

@Sendable
export class OrderSummary {
  count: number = 0;
  total: number = 0;
  tags: collections.Array<string> = new collections.Array<string>();

  constructor(count: number, total: number, tags: collections.Array<string>) {
    this.count = count;
    this.total = total;
    this.tags = tags;
  }
}

@Sendable
export class Product {
  sku: string = '';
  price: number = 0;

  constructor(sku: string, price: number) {
    this.sku = sku;
    this.price = price;
  }
}
