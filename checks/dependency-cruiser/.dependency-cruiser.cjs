/** dependency-cruiser configuration for a React/TS project (copy as .dependency-cruiser.cjs)
 *  Run: npx dependency-cruiser src --config .dependency-cruiser.cjs
 *  Verifies: layer direction, client purity, no fetch/format outside clients,
 *  no repo/service imports from components.
 */
module.exports = {
  forbidden: [
    {
      name: 'no-circular',
      severity: 'error',
      from: {},
      to: { circular: true },
    },
    {
      name: 'clients-are-leaves',
      comment: 'clients must not import services, queries, contexts, components or pages',
      severity: 'error',
      from: { path: '^src/clients/' },
      to: { path: '^src/(services|queries|contexts|components|pages|layouts)/' },
    },
    {
      name: 'mappers-pure',
      comment: 'mappers only translate: no client, service, context, fetch, UI',
      severity: 'error',
      from: { path: '^src/mappers/' },
      to: { path: '^src/(clients|services|queries|contexts|components|pages)/' },
    },
    {
      name: 'utils-pure',
      comment: 'utils are pure helpers: no client, service, context, component imports',
      severity: 'error',
      from: { path: '^src/utils/' },
      to: { path: '^src/(clients|services|queries|contexts|components|pages)/' },
    },
    {
      name: 'fetch-only-in-clients',
      comment: 'network calls happen in clients only',
      severity: 'error',
      from: { pathNot: '^src/clients/' },
      to: { path: '^src/clients/' },
      // network is checked by ast-grep (fetch literal), this rule guards the import edge
    },
    {
      name: 'no-service-locator-in-components',
      comment: 'components/pages must not import clients directly: go through services/queries',
      severity: 'error',
      from: { path: '^src/(components|pages|layouts)/' },
      to: { path: '^src/clients/' },
    },
    {
      name: 'no-interface-import-from-container-except-provider',
      comment: 'only servicesContext may construct services; everyone imports useServices',
      severity: 'warn',
      from: { pathNot: '^src/servicesContext\\.tsx$' },
      to: { path: '^src/services/' },
    },
  ],
  options: {
    doNotFollow: { path: 'node_modules' },
    tsConfig: { fileName: 'tsconfig.app.json' },
    exclude: { path: '(\\.test\\.|\\.spec\\.|\\.d\\.ts$)' },
  },
};
