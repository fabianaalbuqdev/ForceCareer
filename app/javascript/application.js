import "@hotwired/turbo-rails"
import { Application } from "@hotwired/stimulus"
import SelectionController from "controllers/selection_controller"
import ShellController from "controllers/shell_controller"
import UploadController from "controllers/upload_controller"

export const application = Application.start()
application.register("shell", ShellController)
application.register("upload", UploadController)
application.register("selection", SelectionController)
