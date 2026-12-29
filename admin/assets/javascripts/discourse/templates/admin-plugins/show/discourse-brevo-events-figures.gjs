import DBreadcrumbsItem from "discourse/ui-kit/d-breadcrumbs-item";
import { i18n } from "discourse-i18n";
import BrevoFigures from "../../../components/brevo-figures.gjs";

export default <template>
  <DBreadcrumbsItem
    @label={{i18n "brevo_events.figures.title"}}
    @path="/admin/plugins/discourse-brevo-events/figures"
  />

  <BrevoFigures @initial={{@controller.model}} />
</template>
