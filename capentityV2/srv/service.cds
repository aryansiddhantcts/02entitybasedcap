using my.app as db from '../db/schema';

@path: '/product-service'
service ProductService {
  entity Products as projection on db.Products;
}
