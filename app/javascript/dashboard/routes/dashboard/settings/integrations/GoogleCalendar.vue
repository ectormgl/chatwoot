<script setup>
import { ref, computed, onMounted } from 'vue';
import { useRoute } from 'vue-router';
import { useFunctionGetter, useStore } from 'dashboard/composables/store';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';

import ButtonNext from 'next/button/Button.vue';
import googleCalendarClient from 'dashboard/api/googleCalendarAuth.js';

import Integration from './Integration.vue';
import SettingsLayout from '../SettingsLayout.vue';
import BaseSettingsHeader from '../components/BaseSettingsHeader.vue';

const { t } = useI18n();
const store = useStore();
const route = useRoute();

const integrationLoaded = ref(false);
const status = ref({ enabled: false, email: null, calendar_id: null });

const integration = useFunctionGetter(
  'integrations/getIntegration',
  'google_calendar'
);

const integrationAction = computed(() =>
  status.value.enabled ? 'disconnect' : ''
);

const authorize = async () => {
  try {
    const { data } = await googleCalendarClient.generateAuthorization();
    window.location.href = data.url;
  } catch (e) {
    useAlert(t('INTEGRATION_SETTINGS.GOOGLE_CALENDAR.ERROR'));
  }
};

const fetchStatus = async () => {
  try {
    const { data } = await googleCalendarClient.status();
    status.value = data;
  } catch (e) {
    // ignore
  }
};

const disconnect = async () => {
  await googleCalendarClient.disconnect();
  await store.dispatch('integrations/get', 'google_calendar');
  await fetchStatus();
};

onMounted(async () => {
  if (route.query.error === 'oauth_failed') {
    useAlert(t('INTEGRATION_SETTINGS.GOOGLE_CALENDAR.ERROR'));
  }
  await store.dispatch('integrations/get', 'google_calendar');
  await fetchStatus();
  integrationLoaded.value = true;
});
</script>

<template>
  <SettingsLayout :is-loading="!integrationLoaded">
    <template #header>
      <BaseSettingsHeader
        :title="t('INTEGRATION_SETTINGS.GOOGLE_CALENDAR.HEADER')"
        :description="t('INTEGRATION_SETTINGS.GOOGLE_CALENDAR.DESCRIPTION')"
        :back-button-label="t('INTEGRATION_SETTINGS.HEADER')"
      />
    </template>
    <template #body>
      <Integration
        :integration-id="integration.id"
        :integration-logo="integration.logo"
        :integration-name="integration.name"
        :integration-description="integration.description"
        :integration-enabled="status.enabled"
        :integration-action="integrationAction"
        :delete-confirmation-text="{
          title: t('INTEGRATION_SETTINGS.GOOGLE_CALENDAR.DELETE.TITLE'),
          message: t('INTEGRATION_SETTINGS.GOOGLE_CALENDAR.DELETE.MESSAGE'),
        }"
        @delete="disconnect"
      >
        <template #action>
          <ButtonNext
            faded
            blue
            :label="t('INTEGRATION_SETTINGS.CONNECT.BUTTON_TEXT')"
            @click="authorize"
          />
        </template>
      </Integration>

      <div
        v-if="status.enabled"
        class="mt-4 p-4 rounded-md bg-n-alpha-2 text-n-slate-12 text-sm"
      >
        <p v-if="status.email">
          <strong>{{ t('INTEGRATION_SETTINGS.GOOGLE_CALENDAR.CONNECTED_AS') }}:</strong>
          {{ status.email }}
        </p>
        <p v-if="status.calendar_id" class="break-all">
          <strong>{{ t('INTEGRATION_SETTINGS.GOOGLE_CALENDAR.CALENDAR_ID') }}:</strong>
          {{ status.calendar_id }}
        </p>
      </div>
    </template>
  </SettingsLayout>
</template>
