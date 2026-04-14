import { frontendURL } from '../../../helper/URLHelper';

const AgendaView = () => import('./Index.vue');

export const routes = [
  {
    path: frontendURL('accounts/:accountId/agenda'),
    name: 'agenda_dashboard',
    component: AgendaView,
    meta: {
      permissions: ['administrator', 'agent', 'custom_role'],
    },
  },
];
