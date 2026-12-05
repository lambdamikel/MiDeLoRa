;;; -*- Mode: Lisp; Syntax: Ansi-Common-Lisp; Package: CL-USER; Base: 10 -*-
;;;
;;; MiDeLoRa on a Symbolics Lisp machine: Genera 8.3.  This takes the place of
;;; midelora-sysdcl.lisp and its PROVER-DEV: it reads the system definitions
;;; from midelora-sysdcl.lisp, query/queries-sysdcl.lisp and
;;; lracer/lracer-sysdcl.lisp, and compiles (when the source is newer) and
;;; loads the same files in the same order.  CLIM is left out for now.
;;;
;;; Put MiDeLoRa on the machine (the distribution of Symbolics-XL1200-Programs,
;;; or genera-upload.sh), then in a Lisp Listener:
;;;
;;;   Load File SYS:CONTRIBUTED;MIDELORA;MIDELORA-GENERA-SYSDCL.LISP
;;;   (fcl-user::load-midelora :to "prover;abox-queries3")
;;;   (in-package :prover)
;;;   (sat? (and c d (some r e) (all r (not e))))
;;;
;;; (or wherever MiDeLoRa is, e.g. XL1200:>lispm>midelora>).  The loader takes
;;; MiDeLoRa's directory from its own.  The query provers, nRQL and the tests
;;; (abox-queries3 and on) aren't ported yet.

(in-package cl-user)

;;; ANSI CL-USER (FUTURE-COMMON-LISP-USER): "CL-USER" in a Listener can mean
;;; Genera's older COMMON-LISP-USER.
(defparameter *midelora-package* *package*)

;;; MiDeLoRa's directory: the one this file is in.  The binaries get the machine's
;;; type (IBIN on Ivory, VBIN on Open Genera).
(defparameter *midelora-directory*
  (let ((here (or *load-truename* (error "Load this file with Load File."))))
    (make-pathname :name nil :type nil :version nil :defaults here)))

;;; The type of the source files, as the file system writes it.
(defparameter *midelora-source-type* (pathname-type *load-truename*))

(defun midelora-subdirectory (names &optional wild)
  "The directory NAMES (strings) below MiDeLoRa's, with :WILD-INFERIORS when WILD.
Genera's own case (upper) for the names, which a host's pathnames turn into
its customary case."
  (make-pathname :directory (append (pathname-directory *midelora-directory*)
                                    (mapcar #'string-upcase names)
                                    (when wild '(:wild-inferiors)))
                 :name nil :type nil :version nil :defaults *midelora-directory*))

;;; The logical hosts that midelora-sysdcl.lisp and the code use, each
;;; translated to its directory on the machine.
;;;
;;; Genera merges a logical pathname without a directory, such as
;;; "lubm:lubm-0-0.tbox", with the directory of the last physical default
;;; (LUBM:LISPM;LUBM-0-0.TBOX).  The test data hosts LUBM and RESULTS are
;;; flat: any directory of theirs translates to their one directory.

(defun define-midelora-host (host subdirectories &optional flat)
  (fs:set-logical-pathname-host
    host
    :translations
    `((,(concatenate 'string host ":**;*.*.*")
       ,(namestring (make-pathname :name :wild :type :wild :version :wild
				   :defaults (midelora-subdirectory subdirectories (not flat))))))))

(defparameter *midelora-hosts*
  '(("MIDELORA" ()) ("BASE" ()) ("DLMAPS" ())
    ("NRQL-DEV" ("query")) ("NRQL" ("query")) ("LRACER" ("lracer"))
    ("DL-TEST" ("prover" "dl-benchmark-suite"))
    ("LUBM" ("prover" "lubm") :flat) ("RESULTS" ("prover" "results") :flat)))

(dolist (host *midelora-hosts*)
  (apply #'define-midelora-host host))

(defun midelora-physical (name)
  "The physical pathname of NAME (\"midelora:prover;settings.lisp\").  Genera
merges a logical pathname without a directory with the default directory, so
the loader translates the names itself."
  (let* ((colon (position #\: name))
	 (host (assoc (subseq name 0 colon) *midelora-hosts* :test #'string-equal))
	 (rest (subseq name (1+ colon))))
    (let* ((parts (loop for start = 0 then (1+ end)
			for end = (position #\; rest :start start)
			collect (subseq rest start end)
			while end))
	   (file (car (last parts)))
	   (dot (position #\. file :from-end t))
	   (type (and dot (subseq file (1+ dot)))))
      (make-pathname :directory (pathname-directory
				  (midelora-subdirectory (append (second host) (butlast parts))))
		     :name (string-upcase (if dot (subseq file 0 dot) file))
		     ;; .lisp: the type as the file system writes it
		     :type (if (and type (not (string-equal type "lisp")))
			       (string-upcase type)
			       *midelora-source-type*)
		     :version :newest
		     :defaults *midelora-directory*))))

;;; Many MiDeLoRa generic functions have methods with &KEY and methods with
;;; &REST but no &KEY, e.g. REGISTER-CHOICE-POINTS on a list, which applies
;;; itself to each element with the same keyword arguments.  By CLHS 7.6.5 a
;;; method with &REST but no &KEY accepts no keywords, so when it is the only
;;; applicable method a call with keywords is an error, and Genera signals
;;; ":ERROR-P is not a valid keyword"; Allegro and LispWorks accept the call.
;;; This advice makes Genera's CLOS accept it too: when an applicable method
;;; has &REST but no &KEY, all keywords are allowed.

(si::advise clos-internals::keyword-information :around midelora-rest-methods nil
  (if (some #'(lambda (method)
		(multiple-value-bind (required optional rest keysp)
		    (clos-internals::lambda-list-components (clos:method-lambda-list method))
		  (declare (ignore required optional))
		  (and rest (not keysp))))
	    (second si::arglist))
      (values t t)
      :do-it))

;;; A DEFSTRUCT slot without an initform has no specified value until it is set
;;; (CLHS DEFSTRUCT).  Allegro and LispWorks make it NIL, and MiDeLoRa relies on
;;; that, e.g. for PREVIOUS-ACTION of the first action (prover;kernel16).
;;; Genera leaves it unbound ("Slot PREVIOUS-ACTION is unbound").  This advice
;;; makes the constructors of structures compiled from now on put NIL there, as
;;; Genera already does for list and vector structures.

(si::advise clos-internals::defstruct-compute-constructor :before midelora-nil-slots nil
  (unless (member :default-value (cddr si::arglist))
    (setq si::arglist (append si::arglist '(:default-value nil)))))

;;; Code compiled before that advice still leaves such slots unbound: Genera
;;; inlines a structure's constructor into its callers.  Reading an unbound slot
;;; traps, and the trap handler returns what SLOT-UNBOUND returns
;;; (debugger;itrap, DECODE-MEMORY-DATA-ERROR), so read NIL there too.  This
;;; holds for all structures in this world, where it would otherwise be an error.

(defmethod clos:slot-unbound ((class clos:structure-class) instance slot-name)
  (declare (ignore instance slot-name))
  nil)

;;; PROVER-DEV's features.  :MULTIPROCESS-QUERIES is left out: nRQL then
;;; answers queries in the calling process (the tests turn it off anyway).

(dolist (feature '(:midelora :debug :dlmaps :nrql-dev :lracer :owl-datatype-support))
  (pushnew feature *features*))

;;; DEFINE-SYSTEM records the components; the original files' system
;;; definitions are read and evaluated, nothing else in them.

(defvar *midelora-systems* (make-hash-table))

(defmacro define-system (name (&key default-pathname pretty-name subsystem) components)
  (declare (ignore pretty-name subsystem))
  `(setf (gethash ',name *midelora-systems*) (list ,default-pathname ',components)))

(defun read-definitions (file &optional (operators '("(define-system" "(defparameter")))
  "Evaluate the top-level forms of FILE that start a line with one of OPERATORS."
  (let ((text (with-open-file (s (midelora-physical (concatenate 'string "MIDELORA:" file)))
		(let ((out (make-string-output-stream)))
		  (loop for line = (read-line s nil nil)
			while line do (write-line line out))
		  (get-output-stream-string out))))
	(*package* *midelora-package*))
    (dolist (operator operators)
      (loop for start = 0 then (1+ pos)
	    for pos = (search operator text :start2 start)
	    while pos
	    when (or (zerop pos) (char= (char text (1- pos)) #\Newline))
	      do (eval (read-from-string text t nil :start pos))))))

(defun system-files (name &optional (seen (make-hash-table)))
  "The files of system NAME in load order, each system once."
  (unless (gethash name seen)
    (setf (gethash name seen) t)
    (destructuring-bind (default components)
	(or (gethash name *midelora-systems*) (error "No system ~S" name))
      (labels ((walk (c)
		 (cond ((stringp c) (list (concatenate 'string default c)))
		       ((symbolp c) (system-files c seen))
		       ((consp c) (mapcan #'walk (rest c))))))  ; :serial, :parallel
	(walk components)))))

(defvar *midelora-files* nil)

(defun midelora-files ()
  (let ((*features* (remove :clim *features*)))
    (clrhash *midelora-systems*)
    (read-definitions "midelora-sysdcl.lisp" '("(define-system"))
    (read-definitions "query;queries-sysdcl.lisp" '("(define-system"))
    (read-definitions "lracer;lracer-sysdcl.lisp" '("(defparameter"))
    (setq *midelora-files*
	  (append (mapcar #'(lambda (name) (concatenate 'string "LRACER:" name))
			  (symbol-value '*lracer-filenames*))
		  (system-files 'prover)))))

;;; The compiler recurses deeply on a prover's code (DEFINE-PROVER nests the
;;; rules), deeper than a listener's control stack: compiling ALCHN's init
;;; code stopped Lisp ("Error printing ... in extra stack mode").  So files
;;; are compiled in a process of their own, with a big control stack, while
;;; the caller waits.  It uses the caller's window, so its output and an
;;; error's debugger show up there.

(defun compile-with-big-stack (source)
  (let ((terminal *terminal-io*)
	(output *standard-output*)
	(readtable *readtable*)
	(package *package*)
	(features *features*)
	(print-level *print-level*)
	(print-length *print-length*)
	(done nil))
    (process:make-process
      "MiDeLoRa compiler"
      :regular-pdl-size 300000
      :absolute-control-stack-limit 2000000
      :initial-function
      #'(lambda ()
	  (let ((*terminal-io* terminal)
		(*standard-output* output)
		(*error-output* output)
		(*trace-output* output)
		(*readtable* readtable)
		(*package* package)
		(*features* features)
		(*print-level* print-level)
		(*print-length* print-length)
		(si:inhibit-fdefine-warnings :just-warn))
	    (unwind-protect (compile-file source)
	      (setq done t)))))
    (process:process-wait "Compile" #'(lambda () done))))

(defun load-midelora (&key recompile (from 0) to skip (files (midelora-files)))
  "Compile what is newer than its binary and load it all.  FROM skips the first
files, to go on after an error, or starts at the file whose name contains FROM;
TO stops before file number TO, or before the file whose name contains TO; SKIP
lists parts of file names to leave out.  FILES replaces the list of files, e.g.
with (\"midelora:prover;alchi-prover\") for a prover that midelora-sysdcl.lisp
leaves out."
  (let ((si:inhibit-fdefine-warnings :just-warn)
	(*features* (remove :clim *features*))
	;; Genera reads a file without an attribute line (-*- ... -*-) with the
	;; current readtable and package: make them ANSI Common Lisp's.
	(*readtable* (si:lisp-syntax-readtable (si:find-lisp-syntax :ansi-common-lisp)))
	(*package* *midelora-package*)
	;; The compiler prints the form in some of its messages: keep them short.
	(*print-level* 6)
	(*print-length* 12))
    (when (stringp from)
      (setq from (position from files :test #'(lambda (part name) (search part name :test #'char-equal)))))
    (when (stringp to)
      (setq to (position to files :test #'(lambda (part name) (search part name :test #'char-equal)))))
    (loop for name in (nthcdr from files)
	  for i from from below (or to most-positive-fixnum)
	  unless (some #'(lambda (part) (search part name :test #'char-equal)) skip)
	  do (let* ((source (midelora-physical (concatenate 'string name ".lisp")))
		    (binary (compile-file-pathname source)))
	       (format t "~&;;; ~D ~A~%" i name)
	       (when (or recompile
			 (not (probe-file binary))
			 (> (file-write-date source) (file-write-date binary)))
		 (compile-with-big-stack source))
	       (load binary)))))
