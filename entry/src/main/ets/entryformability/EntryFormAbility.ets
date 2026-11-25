import { formBindingData, FormExtensionAbility, formInfo, formProvider } from '@kit.FormKit';
import { Want } from '@kit.AbilityKit';
import { WidgetBridge } from '../service/WidgetBridge';

export default class EntryFormAbility extends FormExtensionAbility {
  onAddForm(want: Want): formBindingData.FormBindingData {
    const rawId = want.parameters?.[formInfo.FormParam.IDENTITY_KEY];
    if (typeof rawId === 'string') {
      WidgetBridge.addFormId(this.context, rawId);
    }
    const payload = WidgetBridge.readPayload(this.context);
    return WidgetBridge.toFormData(payload);
  }

  onUpdateForm(formId: string): void {
    const payload = WidgetBridge.readPayload(this.context);
    formProvider.updateForm(formId, WidgetBridge.toFormData(payload)).catch(() => {
    });
  }

  onRemoveForm(formId: string): void {
    WidgetBridge.removeFormId(this.context, formId);
  }

  onAcquireFormState(want: Want): formInfo.FormState {
    return formInfo.FormState.READY;
  }
}
