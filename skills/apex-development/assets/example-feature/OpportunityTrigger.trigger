// OpportunityTrigger.trigger
// One trigger per object, no logic — it only delegates to the handler. Declare every
// context the feature needs (here, after update). If the org uses the Trigger Actions
// Framework, register actions instead of writing a handler and call:
//   new MetadataTriggerHandler().run();
trigger OpportunityTrigger on Opportunity (after update) {
    new OpportunityTriggerHandler().run();
}
