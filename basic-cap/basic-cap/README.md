# Basic CAP Project
### Entity-Based Custom Service for SAP Service Cloud V2

---

## Project Structure

```
basic-cap/
├── db/
│   ├── schema.cds            ← entity definition
│   └── data/
│       └── my.app-Products.csv  ← seed data
├── srv/
│   └── service.cds           ← OData service
├── .cdsrc.json               ← local dev config
└── package.json
```

---

## Entities

**Products**
| Field | Type | Notes |
|---|---|---|
| ID | UUID | auto-generated |
| name | String(100) | mandatory |
| description | String(500) | |
| price | Decimal(10,2) | |
| category | String(50) | |
| inStock | Boolean | default true |
| createdAt / modifiedAt | DateTime | auto (managed) |

---

## STEP 1 — Local Development with SQLite

### Install dependencies
```bash
npm install
```

### Run locally
```bash
npm run dev
```

Server starts at: **http://localhost:4004**

### Test endpoints
```
GET http://localhost:4004/product-service/Products
GET http://localhost:4004/product-service/Products('11111111-0000-0000-0000-000000000001')
GET http://localhost:4004/product-service/$metadata
```

### SQLite database file
A `db.sqlite` file is created in the project root on first run.
Data persists across restarts (unlike `:memory:`).

To reset the database, delete `db.sqlite` and restart.

---

## STEP 2 — Deploy to SAP BTP (Cloud Foundry)

### Prerequisites
- SAP BTP account with Cloud Foundry environment
- CF CLI installed: https://docs.cloudfoundry.org/cf-cli/install-go-cli.html
- MBT (Multi-Target Build Tool): `npm install -g mbt`
- CF MTA plugin: `cf install-plugin multiapps`

### 2a — Login to BTP Cloud Foundry
```bash
cf login -a https://api.cf.<region>.hana.ondemand.com
# Enter your BTP email and password
# Select your org and space
```

### 2b — Create mta.yaml
Create `mta.yaml` in the project root:

```yaml
_schema-version: '3.1'
ID: basic-cap
version: 1.0.0
description: Basic CAP Entity-Based Custom Service

parameters:
  enable-parallel-deployments: true

modules:
  - name: basic-cap-srv
    type: nodejs
    path: .
    parameters:
      memory: 256M
      disk-quota: 512M
    build-parameters:
      builder: npm
      ignore:
        - node_modules/
        - db.sqlite
        - .env
    requires:
      - name: basic-cap-db

resources:
  - name: basic-cap-db
    type: org.cloudfoundry.managed-service
    parameters:
      service: sqlite
      service-plan: default
```

> **Note:** SAP BTP does not support SQLite in production.
> For BTP deployment use SAP HANA Cloud (see Step 3).
> SQLite is for **local development only**.

### 2c — Build the MTA archive
```bash
mbt build
```
This creates: `mta_archives/basic-cap_1.0.0.mtar`

### 2d — Deploy to BTP
```bash
cf deploy mta_archives/basic-cap_1.0.0.mtar
```

### 2e — Check deployment
```bash
cf apps
cf logs basic-cap-srv --recent
```

---

## STEP 3 — Connect to SAP HANA Cloud (Production DB)

SQLite only works locally. For BTP deployment, switch to HANA.

### 3a — Install HANA adapter
```bash
npm install @cap-js/hana
```

### 3b — Update package.json cds config
```json
"cds": {
  "requires": {
    "[production]": {
      "db": {
        "kind": "hana-cloud"
      }
    },
    "[development]": {
      "db": {
        "kind": "sqlite",
        "credentials": { "database": "db.sqlite" }
      }
    }
  }
}
```

This keeps SQLite for local dev and uses HANA on BTP automatically.

### 3c — Update mta.yaml with HANA resources
```yaml
_schema-version: '3.1'
ID: basic-cap
version: 1.0.0

modules:
  - name: basic-cap-srv
    type: nodejs
    path: .
    parameters:
      memory: 256M
    build-parameters:
      builder: npm
      ignore: [node_modules/, db.sqlite]
    requires:
      - name: basic-cap-db
      - name: basic-cap-uaa

  - name: basic-cap-db-deployer
    type: hdb
    path: db
    requires:
      - name: basic-cap-db

resources:
  - name: basic-cap-db
    type: com.sap.xs.hdi-container
    parameters:
      service: hana
      service-plan: hdi-shared

  - name: basic-cap-uaa
    type: org.cloudfoundry.managed-service
    parameters:
      service: xsuaa
      service-plan: application
      config:
        xsappname: basic-cap
        tenant-mode: dedicated
```

### 3d — Rebuild and redeploy
```bash
mbt build
cf deploy mta_archives/basic-cap_1.0.0.mtar
```

---

## STEP 4 — Connect to SAP Service Cloud V2

### 4a — Generate service JSON
```bash
npm run build:json
# creates: service.json
```

### 4b — Get your deployed service URL
```bash
cf app basic-cap-srv
# Note the "routes" URL e.g. https://basic-cap-srv.cfapps.<region>.hana.ondemand.com
```

### 4c — Create Communication System
1. Open SAP Service Cloud V2
2. Go to **System Settings → Communication Systems**
3. Click **Create**
4. Enter:
   - Name: `BTP-CAP-ProductService`
   - Host URL: `https://basic-cap-srv.cfapps.<region>.hana.ondemand.com`
   - Authentication: **OAuth 2.0**
   - Client ID / Secret: from XSUAA service key in BTP

### 4d — Register Custom Service
1. Go to **User Menu → Settings → All Settings**
2. Navigate to **Extensibility → Custom Services**
3. Click **Create → Entity-Based**
4. Upload `service.json`
5. Link to the Communication System from 4c

### 4e — Create Communication Arrangement
1. Go to **Communication Arrangements**
2. Click **Create**
3. Select the Communication System
4. Set service path: `/product-service`
5. Save

### 4f — Configure UI View
1. On the **UI View** screen click **Create**
2. Select **List + Detail** pattern
3. Map fields to columns as needed

### 4g — Assign to Business Role
1. Go to **Business Roles**
2. Open relevant role (e.g. Service Agent)
3. Add the custom service under **Business Services**
4. Save and activate

---

## SQLite vs HANA comparison

| Feature | SQLite | SAP HANA Cloud |
|---|---|---|
| Local development | ✅ Yes | ❌ Needs BTP |
| BTP deployment | ❌ No | ✅ Yes |
| Setup effort | None | Moderate |
| Cost | Free | BTP credits |
| File location | `db.sqlite` in project | HDI container on BTP |
| Reset data | Delete `db.sqlite` | Drop + redeploy HDI |

---

## Quick command reference

```bash
# Local dev
npm install          # install dependencies
npm run dev          # start with live reload → http://localhost:4004
npm run build:json   # generate service.json for Service Cloud V2

# BTP deploy
mbt build            # build MTA archive
cf login             # login to Cloud Foundry
cf deploy mta_archives/basic-cap_1.0.0.mtar  # deploy to BTP
cf apps              # check running apps
cf logs basic-cap-srv --recent  # view logs
```
