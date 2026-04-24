namespace my.app;

using { cuid, managed } from '@sap/cds/common';

entity Products : cuid, managed {
  name        : String(100)  @mandatory;
  description : String(500);
  price       : Decimal(10,2);
  category    : String(50);
  inStock     : Boolean default true;
}
