'use client';

import Link from 'next/link';
import { PageHeader, PageSkeleton, ConfirmModal, type FeatureMatrixResponse } from '@gym360/ui';
import { useAdminUsers, useGyms, usePlanFeatureMatrix, usePlanChangeLogs } from '@/lib/hooks';
import { planChangeLine, type Names } from '@/lib/plan-changes';
import { buildFeatureMatrix } from '@/lib/plans';
import { ActionErrorBanner } from '@/components/gym-detail/gym-detail-header';
import { useGuardedSave } from '@/components/plans/use-guarded-save';
import { LoadErrorBanner } from '@/components/plans/load-error-banner';
import {
  DeployBar,
  DeployHeaderButton,
  FeatureMatrixSection,
  FeaturesSection,
  PlanChangeLogSection,
  PlansSection,
} from '@/components/plans/plans-sections';
import { CreateFeatureModal, EditFeatureModal, PlanFormModal } from '@/components/plans/plan-modals';
import { useFeatureEditor, useMatrixDeploy, usePlanEditor } from '@/components/plans/use-plans-page';

/** The change log in words. Gyms and people are read for their names only. */
function usePlanChanges(plans: Names['plans'], features: Names['features']) {
  const { data: log } = usePlanChangeLogs();
  const { data: gyms } = useGyms();
  const { data: people } = useAdminUsers();
  const names = { plans, features, gyms: gyms?.data ?? [], people: (people?.data ?? []).map((u) => ({ id: u.id, name: `${u.firstName} ${u.lastName}` })) };
  return (log?.data.items ?? []).map((entry) => planChangeLine(entry, names));
}

export default function PlansPage() {
  const { data, isError, refetch } = usePlanFeatureMatrix();
  if (isError) return <LoadErrorBanner message="Failed to load plans data. Please refresh the page." onRetry={() => void refetch()} />;
  return data ? <PlansAndFeatures {...data.data} /> : <PageSkeleton />;
}

function PlansAndFeatures({ plans, features, matrix }: FeatureMatrixResponse) {
  const { busy, saveError, clearSaveError, run } = useGuardedSave();
  const featureMatrix = buildFeatureMatrix(matrix);
  const planChanges = usePlanChanges(plans, features);
  const deploy = useMatrixDeploy(run);
  const planEditor = usePlanEditor(run);
  const featureEditor = useFeatureEditor(run);
  const { deletePlan } = planEditor;

  return (
    <div className="space-y-6">
      <ActionErrorBanner message={saveError} onDismiss={clearSaveError} />
      <PageHeader
        title="Plans & Features"
        description="Manage subscription plans, features, and the feature matrix"
        actions={<DeployHeaderButton pendingChanges={deploy.pendingChanges} onDeploy={deploy.openDeployModal} />}
      />

      <div className="rounded-lg border border-blue-200 bg-blue-50 px-4 py-3 text-sm text-blue-800 dark:border-blue-900 dark:bg-blue-950/40 dark:text-blue-200">
        Which features a gym sees is now managed per gym under{' '}
        <Link href="/feature-flags" className="font-medium underline">Feature Flags</Link> (presets and overrides).
        Plans here only set seat and storage limits. / يتم التحكم في ميزات كل نادٍ من صفحة «التحكم في الميزات»، والخطط هنا للحدود فقط.
      </div>

      <DeployBar pendingChanges={deploy.pendingChanges} onDeploy={deploy.openDeployModal} />

      <PlansSection
        plans={plans}
        onCreate={planEditor.openCreatePlan}
        onEdit={planEditor.openEditPlan}
        onDelete={planEditor.setDeletePlan}
      />

      <FeaturesSection features={features} onAdd={featureEditor.openCreateFeature} onEdit={featureEditor.openEditFeature} />

      <FeatureMatrixSection
        plans={plans}
        features={features}
        featureMatrix={featureMatrix}
        togglingCell={deploy.togglingCell}
        onToggle={deploy.handleToggleMatrix}
      />

      {/* Override Audit */}
      <PlanChangeLogSection lines={planChanges} />

      {/* Deploy Modal */}
      <ConfirmModal
        open={deploy.showDeployModal}
        onClose={deploy.closeDeployModal}
        onConfirm={deploy.handleDeploy}
        title="Deploy Configuration Changes"
        description="Deploy all pending configuration changes? This will push updates to all connected clients via SignalR and FCM."
        confirmLabel="Deploy Now"
        variant="success"
      />

      <PlanFormModal
        open={planEditor.showPlanModal}
        onClose={planEditor.closePlanModal}
        onSave={planEditor.handleSavePlan}
        busy={busy}
        isEditing={planEditor.isEditingPlan}
        form={planEditor.planForm}
        setForm={planEditor.setPlanForm}
      />

      {/* Delete Plan Confirm */}
      <ConfirmModal
        open={!!deletePlan}
        onClose={() => planEditor.setDeletePlan(null)}
        onConfirm={planEditor.handleDeletePlan}
        title="Delete Plan"
        description={`${deletePlan?.name ?? 'This plan'} will be switched off, so no gym can be put on it any more. Gyms already on it keep it.`}
        confirmLabel="Delete"
        variant="danger"
        isLoading={busy}
      />

      <EditFeatureModal
        open={!!featureEditor.editingFeature}
        onClose={featureEditor.closeEditFeature}
        onSave={featureEditor.handleSaveFeature}
        busy={busy}
        form={featureEditor.featureForm}
        setForm={featureEditor.setFeatureForm}
      />

      <CreateFeatureModal
        open={featureEditor.showFeatureModal}
        onClose={featureEditor.closeCreateFeature}
        onCreate={featureEditor.handleCreateFeature}
        busy={busy}
        canCreate={featureEditor.canCreateFeature}
        form={featureEditor.createFeatureForm}
        setForm={featureEditor.setCreateFeatureForm}
      />
    </div>
  );
}
